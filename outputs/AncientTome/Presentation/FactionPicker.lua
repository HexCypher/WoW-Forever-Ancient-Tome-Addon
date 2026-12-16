local _, T = ...
local F,L=T.Factions,T.Logic
local ink, muted, red={.24,.14,.08},{.43,.29,.16},{.56,.19,.05}

local function choose(picker,choice)
    local kind=picker.kind
    picker.menu:Hide()
    if not kind or F:Get(kind)==choice then return end
    F:Set(kind,choice)
    T.leaf=1
    if kind=="gear" then
        L.current.first=1
        T.Equipment.previous={}
        T.Equipment:Paint()
    else
        -- A new side can move matches across the result limit. Re-run the
        -- search or destination plan, preserving query and progress settings.
        T.searchRoute=nil
        T.planRoute=nil
        T:RenderKnowledge(true)
    end
end

local function create(k,button,label)
    local picker={choices={}}
    local menu=CreateFrame("Frame",nil,k)
    menu:SetSize(217,198);menu:SetFrameLevel(k:GetFrameLevel()+9)
    menu:EnableMouse(true)
    local border=menu:CreateTexture(nil,"BACKGROUND")
    border:SetAllPoints(menu);border:SetColorTexture(.29,.15,.07,1)
    local paper=menu:CreateTexture(nil,"BORDER")
    paper:SetPoint("TOPLEFT",menu,"TOPLEFT",2,-2);paper:SetSize(213,194)
    paper:SetColorTexture(.88,.76,.54,1)
    picker.menu=menu
    picker.title=label(menu,"",13,9,191,16,ink,"Fonts\\MORPHEUS.TTF")
    for i,value in ipairs(F.choices) do
        local choice=value
        local b=button(menu,F.names[choice],10,31+(i-1)*25,197,function()choose(picker,choice)end,ink)
        b:SetHeight(24)
        b.mark=b:CreateTexture(nil,"ARTWORK")
        b.mark:SetAllPoints(b);b.mark:SetColorTexture(.50,.24,.06,.21)
        picker.choices[choice]=b
    end
    label(menu,"Both factions also shows entries with no faction data.",12,160,193,11,muted)
    picker.button=button(k,"",0,0,154,function()
        if menu:IsShown() then menu:Hide();return end
        for choice,b in pairs(picker.choices) do
            local selected=choice==F:Get(picker.kind)
            b.mark:SetShown(selected)
            b.caption:SetText((selected and "  >  " or "      ")..F.names[choice])
        end
        menu:Show()
    end,red,12)
    picker.button:SetFrameLevel(k:GetFrameLevel()+5)
    menu:Hide()
    return picker
end

function T:SyncFactionPicker(k,button,label)
    local route=L.current
    local gear=route.mode=="equipment"
    local quests=route.mode=="areas" or route.mode=="areaquests"
        or (route.mode=="chapter" and route.chapter=="quests")
        or (route.mode=="search" and (not route.kind or route.kind=="quest"))
    if not k.picker and not (gear or quests) then return end
    k.picker=k.picker or create(k,button,label)
    local p=k.picker
    if p.route~=route or not (gear or quests) then p.menu:Hide() end
    p.route=route
    p.button:SetShown(gear or quests)
    if not (gear or quests) then p.kind=nil;return end
    p.kind=gear and "gear" or "quest"
    p.title:SetText(gear and "Equipment sources" or "Quest faction")
    p.button:ClearAllPoints()
    p.button:SetPoint("TOPLEFT",k,"TOPLEFT",gear and 277 or 570,-191)
    p.button:SetWidth(gear and 155 or 288)
    p.button.caption:SetWidth(gear and 155 or 288)
    p.button.caption:SetJustifyH(gear and "RIGHT" or "LEFT")
    p.button.caption:SetText((gear and "" or "Quests   /   ")..F.names[F:Get(p.kind)].."  >")
    p.menu:ClearAllPoints()
    p.menu:SetPoint("TOPLEFT",k,"TOPLEFT",gear and 213 or 570,-217)
end
