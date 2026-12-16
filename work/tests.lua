unpack = table.unpack
tinsert = table.insert
local assertions = 0
local function check(condition, message)
    assertions = assertions + 1
    assert(condition, message)
end
local objects, frames = {}, {}
local methods = {}
local function object(kind, name, parent)
    local o = setmetatable({kind=kind, name=name, parent=parent, shown=true, enabled=true, scripts={}, level=parent and parent.level+1 or 1, scroll=0}, {__index=methods})
    table.insert(objects,o)
    if name then _G[name] = o end
    return o
end
function CreateFrame(kind,name,parent) local o=object(kind,name,parent);table.insert(frames,o);return o end
function methods:CreateFontString() return object('FontString',nil,self) end
function methods:CreateTexture() return object('Texture',nil,self) end
function methods:SetScript(event,fn) self.scripts[event]=fn end
function methods:RegisterEvent(event) self.events=self.events or {};self.events[event]=true end
function methods:UnregisterEvent(event) self.events[event]=nil end
function methods:SetSize(w,h) self.width=w;self.height=h end
function methods:SetPoint(...) self.point={...} end
function methods:GetPoint() return unpack(self.point) end
function methods:ClearAllPoints() self.point=nil end
function methods:SetAllPoints(parent) self.allPoints=parent end
function methods:SetFont(font,size) self.font=font;self.size=size;return true end
function methods:SetText(text) self.text=text;if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,false) end end
function methods:GetText() return self.text or '' end
function methods:GetNumLetters() return #self:GetText() end
function methods:SetShown(shown) if shown then self:Show() else self:Hide() end end
function methods:Show() self.shown=true end
function methods:Hide() local was=self.shown;self.shown=false;if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
function methods:IsShown() return self.shown and (not self.parent or self.parent:IsShown()) end
function methods:SetAlpha(alpha) self.alpha=alpha end
function methods:SetScale(scale) self.scale=scale end
function methods:SetEnabled(value) self.enabled=value end
function methods:SetFrameLevel(level) self.level=level end
function methods:GetFrameLevel() return self.level end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:ClearFocus() self.focus=false end
function methods:HasFocus() return self.focus end
function methods:SetScrollChild(child) self.child=child end
function methods:SetVerticalScroll(scroll) self.scroll=scroll end
function methods:GetVerticalScroll() return self.scroll end
function methods:GetVerticalScrollRange() return 1000 end
for _, name in ipairs({'SetJustifyH','SetJustifyV','SetTextColor','SetSpacing','SetColorTexture','SetMultiLine','SetAutoFocus','SetMaxLetters','SetCursorPosition','SetTexCoord','SetFrameStrata','SetMovable','SetClampedToScreen','EnableMouse','EnableMouseWheel','SetTexture','RegisterForDrag','StartMoving','StopMovingOrSizing','SetOwner','AddLine'}) do
    methods[name]=function() end
end
UIParent=object('Frame','UIParent');UIParent:SetSize(1920,1080)
GameTooltip=object('Frame','GameTooltip')
UISpecialFrames={}
SlashCmdList={}
DEFAULT_CHAT_FRAME={AddMessage=function() end}
SOUNDKIT={IG_SPELLBOOK_OPEN=1,IG_SPELLBOOK_CLOSE=2,IG_ABILITY_PAGE_TURN=3}
local sounds=0
PlaySound=function() sounds=sounds+1 end
local Tome={}
local function load(name) assert(loadfile('outputs/AncientTome/'..name))('AncientTome',Tome) end
load('Content.lua');load('State.lua')
check(#Tome.chapters==6,'six chapters')
local db=Tome:Initialize({spread=99,bookmark=-2,scale=math.huge,notes={left='remember this'},position={point='bad',x='bad'}})
check(db.spread==6 and db.bookmark==1,'corrupt indices bounded')
check(db.scale==1 and db.position.x==0 and db.position.point=='CENTER','invalid settings normalized')
check(db.notes.left=='remember this' and db.notes.right=='','notes preserved')
Tome:SetSpread(1);Tome:Turn(-1);check(db.spread==1,'first page boundary')
Tome:SetSpread(6);Tome:Turn(1);check(db.spread==6,'last page boundary')
Tome:SetSpread(4);Tome:Bookmark();Tome:SetSpread(2)
check(db.bookmark==4,'independent persistent bookmark')
check(Tome:PageNumber('left')==3 and Tome:PageNumber('right')==4,'paired folios')
Tome:SetNote('left','Here be dragons');Tome:SetNote('bogus','discard')
check(db.notes.left=='Here be dragons' and db.notes.bogus==nil,'note editing scoped')
Tome.db.sound=false;Tome:Play('turn');check(sounds==0,'sound disabled respected')
Tome.db.sound=true;Tome:Play('turn');check(sounds==1,'page sound played')
load('Book.lua');load('Bootstrap.lua')
local eventFrame=frames[#frames]
AncientTomeDB=db
eventFrame.scripts.OnEvent(eventFrame,'ADDON_LOADED','OtherAddon')
check(SlashCmdList.ANCIENTTOME==nil,'other addons ignored')
eventFrame.scripts.OnEvent(eventFrame,'ADDON_LOADED','AncientTome')
check(type(SlashCmdList.ANCIENTTOME)=='function','slash commands registered')
check(Tome.frame==nil,'UI built lazily')
SlashCmdList.ANCIENTTOME('')
check(Tome.frame:IsShown() and Tome.cover:IsShown() and not Tome.open:IsShown(),'cover opens first')
Tome:OpenBook()
check(Tome.isOpen and Tome.open:IsShown() and not Tome.cover:IsShown(),'cover opens to book')
check(Tome.db.spread==2,'last page restored')
for i=1,#Tome.chapters do
    Tome:GoTo(i,true)
    check(Tome.left.initial.shown and Tome.left.title.text==Tome.chapters[i].left.title:sub(2),'illuminated chapter '..i)
end
check(not Tome.next.enabled and Tome.previous.enabled,'end navigation states')
check(Tome.left.noteScroll.shown and Tome.left.note.shown,'notes accessible')
Tome.left.note:SetText('a new note');Tome.left.note.scripts.OnTextChanged(Tome.left.note,true)
check(db.notes.left=='a new note','typing saved immediately to database')
Tome.left.note.scripts.OnCursorChanged(Tome.left.note,0,-420,2,20)
check(Tome.left.noteScroll.scroll==168,'long notes scroll with cursor')
Tome:GoTo(1,true)
check(Tome.contents.shown and not Tome.previous.enabled,'index navigation state')
check(not Tome.left.noteScroll.shown,'notes hidden outside journal')
Tome:GoTo(3)
check(Tome.transition~=nil and db.spread==1,'animated turn starts')
Tome.frame.scripts.OnUpdate(Tome.frame,0.20)
check(db.spread==3,'turn changes content halfway')
Tome.frame.scripts.OnUpdate(Tome.frame,0.25)
check(Tome.transition==nil and Tome.frame.scripts.OnUpdate==nil,'idle animation handler removed')
Tome:GoTo(4);Tome:GoTo(5)
Tome:FinishTurn();check(db.spread==5,'rapid navigation settles on requested leaf')
Tome:GoTo(2);Tome.frame:Hide()
check(Tome.transition==nil and db.spread==2,'hiding mid-turn leaves consistent state')
SlashCmdList.ANCIENTTOME('notes')
check(Tome.frame:IsShown() and db.spread==6,'notes shortcut')
SlashCmdList.ANCIENTTOME('scale 0.75');check(db.scale==0.75,'scale command')
SlashCmdList.ANCIENTTOME('scale bad');check(db.scale==0.75,'invalid scale rejected')
SlashCmdList.ANCIENTTOME('reset');check(db.scale==1 and db.notes.left=='a new note','reset preserves notes')
UIParent:SetSize(800,600);Tome:Fit();check(Tome.frame.scale<0.8,'small screens fit')
check(UISpecialFrames[1]=='AncientTomeFrame','Escape registration')
local old=Tome.db;Tome:Initialize(old);check(Tome.db.notes.left=='a new note' and Tome.db.bookmark==4,'reload preserves notes and bookmark')
print('ALL BEHAVIOR CHECKS PASSED: '..assertions..' assertions (mocked WoW UI; not live-client validation).')
