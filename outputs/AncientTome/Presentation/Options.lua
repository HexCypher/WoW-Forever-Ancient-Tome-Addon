local _,T=...
local ink,gold={.24,.14,.08},{.82,.65,.36}
local function label(parent,value,x,y,width,size)
    local f=parent:CreateFontString(nil,"OVERLAY");f:SetFont("Fonts\\FRIZQT__.TTF",size or 14,"")
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);f:SetSize(width,25);f:SetJustifyH("LEFT");f:SetJustifyV("TOP")
    f:SetTextColor(unpack(ink));f:SetText(value);return f
end
local function toggle(parent,title,x,y,read,write)
    local b=CreateFrame("Button",nil,parent);b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);b:SetSize(290,29)
    b.caption=label(b,"",0,4,290)
    function b:Refresh()self.caption:SetText((read() and "[x]  "or "[ ]  ")..title)end
    b:SetScript("OnClick",function()write(not read());T:SyncOptions()end)
    b:SetScript("OnEnter",function()b.caption:SetTextColor(.65,.31,.09)end)
    b:SetScript("OnLeave",function()b.caption:SetTextColor(unpack(ink))end)
    return b
end
local function slider(parent,title,x,y,minimum,maximum,read,write,suffix)
    local s=CreateFrame("Slider",nil,parent)
    s:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-(y+25));s:SetSize(290,18)
    s:SetOrientation("HORIZONTAL");s:SetMinMaxValues(minimum,maximum);s:SetValueStep(1);s:SetObeyStepOnDrag(true)
    local track=s:CreateTexture(nil,"BACKGROUND");track:SetPoint("CENTER",s,"CENTER",0,0);track:SetSize(290,3);track:SetColorTexture(.43,.29,.16,.6)
    local thumb=s:CreateTexture(nil,"ARTWORK");thumb:SetSize(10,18);thumb:SetColorTexture(.52,.29,.10,1);s:SetThumbTexture(thumb)
    s.caption=label(parent,"",x,y,290)
    function s:Refresh()
        self.refreshing=true;local value=math.floor(read()+.5);self:SetValue(value)
        self.caption:SetText(title..": "..value..suffix);self.refreshing=false
    end
    s:SetScript("OnValueChanged",function(_,value)
        if s.refreshing then return end
        write(math.floor(value+.5));s:Refresh()
    end)
    return s
end

function T:CreateOptions()
    if self.options then return end
    local f=CreateFrame("Frame",nil,self.knowledge);f:SetAllPoints(self.knowledge);self.options=f;f.controls={}
    local function add(name,widget)f.controls[name]=widget end
    local function apply()self.Launcher:Apply()end
    add("shown",toggle(f,"Show floating tome icon",140,222,function()return self.db.launcher.shown end,function(v)self.db.launcher.shown=v;apply()end))
    add("size",slider(f,"Icon size",140,266,24,128,function()return self.db.launcher.size end,function(v)self.db.launcher.size=v;apply()end," px"))
    add("x",slider(f,"Horizontal position",140,330,0,100,function()return self.db.launcher.x*100 end,function(v)self.db.launcher.x=v/100;apply()end,"%"))
    add("y",slider(f,"Vertical position",140,394,0,100,function()return self.db.launcher.y*100 end,function(v)self.db.launcher.y=v/100;apply()end,"%"))
    add("locked",toggle(f,"Lock icon dragging",140,456,function()return self.db.launcher.locked end,function(v)self.Launcher:StopDrag();self.db.launcher.locked=v end))
    local reset=CreateFrame("Button",nil,f);reset:SetPoint("TOPLEFT",f,"TOPLEFT",140,-493);reset:SetSize(290,28)
    label(reset,"Restore icon size and position",0,4,290,13)
    reset:SetScript("OnClick",function()self.Launcher:Reset();self:SyncOptions()end);f.reset=reset
    local options={{"enabled","Show item-use annotations"},{"quests","Quest uses"},{"crafting","Crafting professions"},{"vendor","Vendor sell value (each)"}}
    for i,row in ipairs(options)do
        local key=row[1]
        add(key,toggle(f,row[2],570,222+(i-1)*48,function()return self.db.itemTooltip[key]end,function(v)self.db.itemTooltip[key]=v end))
    end
    local hint=label(f,"Known uses appear beneath an item's normal tooltip.\n\nQuestieDB supplies quest references. Profession uses include the bundled Forever index and your observed recipes.\n\nRe-hover an item after changing these options.",570,420,290,12);hint:SetHeight(104)
    self:SyncOptions()
end

function T:SyncOptions()
    if not self.options then return end
    for _,control in pairs(self.options.controls)do control:Refresh()end
end
