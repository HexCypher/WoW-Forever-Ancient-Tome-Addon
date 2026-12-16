local _, T = ...
local E, C, R, L = T.Equipment, T.Compat, T.Registry, T.Logic
local ink, faded, accent = {.24,.14,.08}, {.43,.29,.16}, {.59,.22,.06}
local modes = {{"all","All levels"},{"now","Now"},{"soon","Soon"},{"check","Unverified"}}

local function active()
    return L.current.mode=="equipment" and T.knowledgeMode and T.frame and T.frame:IsShown()
        and T.open:IsShown() and E.panel and E.panel:IsShown()
end

local function selectButton(b,selected)
    b.mark:SetShown(selected)
    b.caption:SetTextColor(unpack(selected and ink or faded))
end

local function statsText(stats,delta)
    local lines=E:StatLines(stats,delta)
    if not lines then return delta and "Change unavailable" or "Stats unavailable" end
    if #lines==0 then return delta and "No change" or "No numeric bonuses reported" end
    local text={}
    for i,stat in ipairs(lines) do
        local s=stat[2].." "..C:Plain(stat[1])
        if delta then s=(stat[3]>0 and "|cff235623" or "|cff962b1c")..s.."|r" end
        text[i]=s
    end
    return table.concat(text,", ")
end

local function describe(item,job,selected)
    if not item.stats and item.link and not C:InCombat() and C:Has("C_Item.GetItemStats") then
        item.stats=C:Call("C_Item.GetItemStats",item.link)
    end
    local state=item.status=="now" and "Ready" or item.status=="soon" and "Soon" or "Unverified"
    local title=state.." / Lv "..item.required
    if item.subtype and item.subtype~="" then title=title.." / "..C:Plain(item.subtype) end
    title=title.." / "..item.source
    local lines={title,statsText(item.stats,false)}
    for _,slot in ipairs(item.slots) do
        if selected==0 or selected==slot then
            local changes,other=E:Difference(item,slot,job.worn)
            local name=E.names[slot]
            if other then name="Both hands" elseif job.worn[slot].empty then name=name.." (empty)" end
            lines[#lines+1]=name.."   "..statsText(changes,true)
        end
    end
    return table.concat(lines,"\n")
end

local function tooltip(b)
    local item=b.item
    if not item or (GameTooltip.IsForbidden and GameTooltip:IsForbidden()) then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    if not (item.link and GameTooltip.SetHyperlink and not C:InCombat() and pcall(GameTooltip.SetHyperlink,GameTooltip,item.link)) then
        GameTooltip:SetText(C:Plain(item.title),.9,.76,.47)
    end
    GameTooltip:AddLine(b.description:gsub("|cff235623","|cff88ee88"):gsub("|cff962b1c","|cffff9999"),.9,.86,.77,true)
    GameTooltip:AddLine("Click for a full comparison and item sources",.83,.72,.48,true)
    GameTooltip:Show()
end

function E:Create(k,button,label)
    local panel=CreateFrame("Frame",nil,k)
    panel:SetAllPoints(k);panel:SetFrameLevel(k:GetFrameLevel()+2)
    self.panel=panel
    panel.slots={};panel.modes={};panel.rows={}
    local function choice(x,y,w,field,value)
        local b=button(panel,"",x,y,w,function()self:Filter(field,value)end,faded,12)
        b:SetHeight(23)
        b.mark=b:CreateTexture(nil,"BACKGROUND");b.mark:SetAllPoints(b);b.mark:SetColorTexture(.54,.28,.07,.17)
        return b
    end
    for i,mode in ipairs(modes) do
        local x=({570,652,706,769})[i]
        local width=({78,50,59,93})[i]
        local b=choice(x,120,width,"when",mode[1])
        b.caption:SetText(mode[2]);b.caption:SetJustifyH("CENTER")
        panel.modes[mode[1]]=b
    end
    panel.info=label(panel,"",140,195,135,12,ink)
    for slot=0,#self.names do
        local column=math.floor(slot/10)
        local b=choice(140+column*149,226+(slot%10)*24,141,"slot",slot)
        b.count=label(b,"",104,4,33,11,faded);b.count:SetJustifyH("RIGHT")
        b.caption:SetWidth(104);b.caption:SetText("  "..(self.names[slot] or "All slots"))
        panel.slots[slot]=b
    end
    panel.worn=label(panel,"",140,475,290,12,faded)
    panel.refresh=button(panel,"Check again",140,508,134,function()
        L.current.first=1;self:Start();self:Paint()
    end,accent)
    panel.clear=button(panel,"Clear filters",293,508,137,function()
        k.search:SetText("")
        T.Factions:Set("gear","all")
        k.picker.menu:Hide()
        L.current.slot=0;L.current.when="all";self:Filter("query","")
    end,faded)
    panel.message=label(panel,"",570,215,290,14,ink);panel.message:SetHeight(260)
    panel.measure=label(panel,"",0,0,251,12,ink);panel.measure:SetHeight(0);panel.measure:Hide()
    -- Only visible items need stat lookups, frames or font measurement.
    for i=1,5 do
        local b=button(panel,"",570,202,290,function()end,ink,13)
        b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",0,-2);b.icon:SetSize(30,30)
        b.icon:SetTexCoord(.07,.93,.07,.93)
        b.caption:ClearAllPoints();b.caption:SetPoint("TOPLEFT",b,"TOPLEFT",39,0)
        b.detail=label(b,"",39,20,251,12,faded)
        b:SetScript("OnClick",function()
            if b.item then
                GameTooltip:Hide()
                L:Navigate({mode="compare",key="item:"..b.item.id})
            end
        end)
        b:SetScript("OnEnter",function()b.caption:SetTextColor(unpack(accent));C:Guard("gear-tooltip",tooltip,b)end)
        panel.rows[i]=b
    end
end

function E:Filter(field,value)
    local route=L.current
    if route.mode~="equipment" then return end
    route[field]=value;route.first=1
    self.previous={}
    self:Paint()
end

local function matches(item,query,mode)
    if mode=="all" then
        if item.status=="check" then return false end
    elseif mode~=item.status then return false end
    return query=="" or item.title:lower():find(query,1,true) or tostring(item.id)==query
end

function E:Select(job,route)
    local query=(route.query or ""):lower():match("^%s*(.-)%s*$")
    local when=route.when or "all"
    local slot=route.slot or 0
    local counts,items,unverified={}, {}, 0
    local choice=T.Factions:Get("gear")
    for _,item in ipairs(job and job.results or {}) do
        local allowed=T.Factions:Matches(choice,item.faction)
        if allowed and item.status=="check" then unverified=unverified+1 end
        if allowed and matches(item,query,when) then
            counts[0]=(counts[0] or 0)+1
            local include=slot==0
            for _,target in ipairs(item.slots) do
                counts[target]=(counts[target] or 0)+1
                if target==slot then include=true end
            end
            if include then items[#items+1]=item end
        end
    end
    for i,b in pairs(self.panel.slots) do
        selectButton(b,i==slot);b.count:SetText(tostring(counts[i] or 0))
    end
    for mode,b in pairs(self.panel.modes) do selectButton(b,mode==when) end
    self.items=items
    return unverified
end

function E:DrawItems(first)
    local p,k,job=self.panel,T.knowledge,self.job
    local items=self.items
    local y,last=201,first-1
    for i,b in ipairs(p.rows) do
        b:Hide();b.item=nil
        local item=items[first+i-1]
        if item then
            local name=C:Plain(item.title)
            local description=describe(item,job,L.current.slot or 0)
            p.measure:SetFont("Fonts\\FRIZQT__.TTF",13,"");p.measure:SetText(name)
            local header=math.max(17,p.measure:GetStringHeight()+2)
            p.measure:SetFont("Fonts\\FRIZQT__.TTF",12,"");p.measure:SetText(description)
            local detail=math.max(45,p.measure:GetStringHeight()+3)
            local height=header+detail+12
            if y+height<=534 or i==1 then
                height=math.min(height,534-y)
                b.item=item;b.description=description
                b:ClearAllPoints();b:SetPoint("TOPLEFT",p,"TOPLEFT",570,-y);b:SetSize(290,height)
                b.icon:SetTexture(item.icon or 134400)
                b.caption:SetSize(251,header);b.caption:SetText(name);b.caption:SetTextColor(unpack(ink))
                b.detail:ClearAllPoints();b.detail:SetPoint("TOPLEFT",b,"TOPLEFT",39,-header)
                b.detail:SetSize(251,height-header-5);b.detail:SetText(description)
                b:Show();y=y+height;last=first+i-1
            else
                -- No later row may skip a long item at the page boundary.
                y=534
            end
        end
    end
    self.last=last
    k.leaves[2].folio:SetText(#items>0 and (first.." - "..last.." of "..#items) or "No matches yet")
    local previous,nextPage=first>1,last<#items
    k.previous:SetEnabled(previous);k.previous:SetAlpha(previous and 1 or .3)
    k.next:SetEnabled(nextPage);k.next:SetAlpha(nextPage and 1 or .3)
end

function E:Paint()
    local p,k,job,route=self.panel,T.knowledge,self.job,L.current
    if not p or route.mode~="equipment" then return end
    local slot=route.slot or 0
    k.picker.button.caption:SetText(T.Factions.names[T.Factions:Get("gear")].."  >")
    local unverified=self:Select(job,route)
    local info,message,foot="Select a slot","",""
    if self.error then message=self.error
    elseif job then
        info="Lv "..job.level.."   /   "..job.low.." - "..job.high
        if not job.done then
            if C:InCombat() then foot="Paused during combat"
            elseif not job.indexed then foot="Reading items   "..(job.cursor-1).." / "..(job.ids and #job.ids or "...")
            else foot="Checking gear   "..(job.next-1-job.inflight).." / "..#job.queue end
            message=foot
        else
            foot=unverified.." unverified   /   "..job.missing.." unavailable"
            message="No matches for these filters. Try Both factions, Clear filters or Unverified."
        end
        if #self.items>0 then message="" end
    end
    p.info:SetText(info);p.message:SetText(message)
    local worn=job and job.worn and job.worn[slot]
    p.worn:SetText(worn and ("Wearing   "..C:Plain(worn.title)) or "Choose a slot to see what you wear.")
    k.leaves[1].folio:SetText(foot)
    k.leaves[2].title:SetText(self.names[slot] or "All Slots")
    k.notice:SetText(route.when=="check" and "Eligibility could not be confirmed. Check the requirements in the item tooltip."
        or "Base item stats, then changes by slot. Hover for the item tooltip or click for full details.")
    local first=route.first or 1
    if first>#self.items then
        first=1
        if job and job.done then route.first=1 end
    end
    self:DrawItems(first)
end

function E:Turn(direction)
    if not self.items then return end
    local route=L.current
    local first=route.first or 1
    if direction>0 and self.last<#self.items then
        self.previous[self.last+1]=first
        first=self.last+1
    elseif direction<0 and first>1 then first=self.previous[first] or math.max(1,first-1)
    else return end
    route.first=first;T:Play("turn");self:DrawItems(first)
end

function E:Show(k,button,label)
    if not self.panel then self:Create(k,button,label) end
    self.panel:Show()
    local job=self.job
    if not job or (not job.done and job.serial~=L.serial) or not R:Enabled("armory")
        or not R:Available(T.QuestieProvider) or job.level~=C:Call("UnitLevel","player") then
        self:Start()
    elseif job.dirty and not C:InCombat() then
        job.worn=self:Snapshot();job.dirty=nil
    end
    self:Paint()
end

function E:Open()
    self.job=nil
    if T.knowledgeMode and T.frame and T.frame:IsShown() and T.open:IsShown() then L:Navigate({mode="equipment"})
    else T:OpenKnowledge({mode="equipment"}) end
end

function E:Changed(event)
    if not self.job then return end
    if event=="PLAYER_EQUIPMENT_CHANGED" then self.job.dirty=true
    else self.job=nil end
    if not active() then return end
    T.Live:Queue("gear-refresh",function()
        if not active() then return end
        if not E.job then E:Start()
        elseif not C:InCombat() then E.job.worn=E:Snapshot();E.job.dirty=nil end
        E:Paint()
    end)
end

function E:Resume()
    if active() and self.job and self.job.dirty then
        self.job.worn=self:Snapshot();self.job.dirty=nil
        self:Paint()
    end
end
