local _, T = ...
local C = T.Compat
local I = {}; T.Launcher = I

local function finite(n) return type(n)=="number" and n==n and n~=math.huge and n~=-math.huge end

function I:Apply()
    if not self.button or not T.db then return end
    local db=T.db.launcher
    local width,height=UIParent:GetWidth(),UIParent:GetHeight()
    if not C:IsSafe(width) or not C:IsSafe(height) or not finite(width) or not finite(height) or width<=0 or height<=0 then return end
    local size=db.size
    local halfX,halfY=math.min(.5,size*.35/width),math.min(.5,size*.5/height)
    db.x=math.max(halfX,math.min(1-halfX,db.x));db.y=math.max(halfY,math.min(1-halfY,db.y))
    self.button:SetSize(size*.70,size)
    self.button:ClearAllPoints();self.button:SetPoint("CENTER",UIParent,"BOTTOMLEFT",db.x*width,db.y*height)
    self.button:SetShown(db.shown)
end

function I:StopDrag()
    if not self.dragging then return end
    self.button:StopMovingOrSizing();self.dragging=false
    local x,y=self.button:GetCenter()
    if C:IsSafe(x) and C:IsSafe(y) and finite(x) and finite(y) then
        T.db.launcher.x=x/UIParent:GetWidth();T.db.launcher.y=y/UIParent:GetHeight()
    end
    self:Apply()
    -- Some clients emit OnClick after a completed drag. Suppress that release only.
    self.suppressClick=true
    if C_Timer and C_Timer.After then C_Timer.After(0,function()self.suppressClick=false end)end
    if T.SyncOptions then T:SyncOptions()end
end

function I:Create()
    if self.button then self:Apply();return end
    local b=CreateFrame("Button",nil,UIParent);self.button=b
    b:SetFrameStrata("MEDIUM");b:SetMovable(true);b:SetClampedToScreen(true);b:EnableMouse(true)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp");b:RegisterForDrag("LeftButton")
    b.art=b:CreateTexture(nil,"ARTWORK");b.art:SetAllPoints(b)
    b.art:SetTexture("Interface\\AddOns\\AncientTome\\Media\\Cover.tga")
    b:SetScript("OnClick",function(_,mouseButton)
        if self.suppressClick then self.suppressClick=false;return end
        if mouseButton=="RightButton" then T:OpenKnowledge({mode="options"})
        elseif mouseButton=="LeftButton" then T:Toggle()end
    end)
    b:SetScript("OnDragStart",function()
        if T.db.launcher.locked then return end
        self.dragging=true;GameTooltip:Hide();b:StartMoving()
    end)
    b:SetScript("OnDragStop",function()self:StopDrag()end)
    b:SetScript("OnHide",function()self:StopDrag();GameTooltip:Hide()end)
    b:SetScript("OnEnter",function()
        GameTooltip:SetOwner(b,"ANCHOR_LEFT");GameTooltip:SetText("The Wayfarer's Grimoire",.9,.76,.47)
        GameTooltip:AddLine("Left-click: open / put away\nRight-click: options",.9,.86,.77,true)
        GameTooltip:AddLine(T.db.launcher.locked and "Position locked. Unlock in options." or "Drag to move the tome icon.",.7,.65,.52,true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function()GameTooltip:Hide()end)
    self:Apply()
end

function I:Reset()
    self:StopDrag()
    local db=T.db.launcher
    db.size,db.x,db.y,db.shown,db.locked=64,.90,.30,true,false
    self:Apply()
end
