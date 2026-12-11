local _, T = ...
local C = T.Compat
local LIMIT = 8000

function T:SetAccountNote(side,value)
    if (side~="left" and side~="right") or type(value)~="string" then return false end
    -- EditBox enforces the character limit. Never truncate stored UTF-8 text by bytes.
    self.account.notes[side]=value
    self.account.notes.updatedAt=C:Now()
    return true
end

function T:CloseAccountNotes()
    if not self.accountNotes then return end
    for _,page in ipairs(self.accountNotes.leaves) do page.edit:ClearFocus() end
    self.accountNotes:Hide()
end

function T:CreateAccountNotes()
    if self.accountNotes then return end
    local panel=CreateFrame("Frame",nil,self.knowledge)
    panel:SetAllPoints(self.knowledge);panel:SetFrameLevel(self.knowledge:GetFrameLevel()+3)
    self.accountNotes=panel;panel.leaves={}
    local function label(text,x,y,width)
        local f=panel:CreateFontString(nil,"OVERLAY");f:SetFont("Fonts\\FRIZQT__.TTF",11,"")
        f:SetPoint("TOPLEFT",panel,"TOPLEFT",x,-y);f:SetSize(width,24)
        f:SetJustifyH("LEFT");f:SetJustifyV("TOP");f:SetTextColor(.43,.29,.16);f:SetText(text);return f
    end
    for i,side in ipairs({"left","right"}) do
        local x=i==1 and 140 or 570
        label(i==1 and "Supplies, errands & requests" or "Plans for your other characters",x,208,290)
        local scroll=CreateFrame("ScrollFrame",nil,panel)
        scroll:SetPoint("TOPLEFT",panel,"TOPLEFT",x,-238);scroll:SetSize(290,256)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel",function(_,delta)
            scroll:SetVerticalScroll(math.max(0,math.min(scroll:GetVerticalScrollRange(),scroll:GetVerticalScroll()-delta*35)))
        end)
        local edit=CreateFrame("EditBox",nil,scroll)
        edit:SetSize(286,256);edit:SetFont("Fonts\\FRIZQT__.TTF",14,"");edit:SetTextColor(.24,.14,.08)
        edit:SetMultiLine(true);edit:SetAutoFocus(false);edit:SetMaxLetters(LIMIT);edit:SetSpacing(5)
        scroll:SetScrollChild(edit)
        local hint=label("",x,502,290)
        edit:SetScript("OnTextChanged",function(box,userInput)
            if userInput then T:SetAccountNote(side,box:GetText()) end
            hint:SetText("Account-wide / "..box:GetNumLetters().." of "..LIMIT.." characters")
        end)
        edit:SetScript("OnCursorChanged",function(_,_,y,_,height)
            local top=-y;local offset=scroll:GetVerticalScroll()
            if top<offset then scroll:SetVerticalScroll(math.max(0,top))
            elseif top+height>offset+256 then scroll:SetVerticalScroll(top+height-256) end
        end)
        edit:SetScript("OnEscapePressed",function(box)box:ClearFocus()end)
        edit:SetScript("OnHide",function(box)box:ClearFocus()end)
        panel.leaves[i]={edit=edit,scroll=scroll,side=side}
    end
    panel:SetScript("OnHide",function()for _,page in ipairs(panel.leaves)do page.edit:ClearFocus()end end)
end

function T:SyncAccountNotes()
    self:CreateAccountNotes()
    for _,page in ipairs(self.accountNotes.leaves) do
        local value=self.account.notes[page.side]
        if page.edit:GetText()~=value then page.edit:SetText(value);page.scroll:SetVerticalScroll(0) end
    end
    self.accountNotes:Show()
    self.knowledge.leaves[1].title:SetText("Account Ledger")
    self.knowledge.leaves[2].title:SetText("Shared Notes")
    self.knowledge.leaves[1].folio:SetText("-  Shared leaf I  -")
    self.knowledge.leaves[2].folio:SetText("-  Shared leaf II  -")
    self.knowledge.notice:SetText("Saved as you type; written to disk on normal logout or /reload. Scroll each page for more space.")
end
