local _, Tome = ...
local MEDIA = "Interface\\AddOns\\AncientTome\\Media\\"
local INK = { 0.24, 0.14, 0.08 }
local MUTED = { 0.43, 0.29, 0.16 }
local GOLD = { 0.82, 0.65, 0.36 }
local BODY = "Fonts\\FRIZQT__.TTF"
local DISPLAY = "Fonts\\MORPHEUS.TTF"

-- The initials are finished title ornaments, arranged in four columns.
-- Ordinary headings and untranslated initials keep the full text.
local capitals = "ABCEPQT"
function Tome:ChapterHeading(leaf, parent, title, guide, opening)
    local letter = opening and title:sub(1,1) or nil
    local index = letter and letter:match("^[A-Z]$") and capitals:find(letter,1,true)
    local heading = leaf.title
    if not index and not leaf.initial then heading:SetText(title);return end
    if not leaf.initial then
        leaf.initial = parent:CreateTexture(nil,"ARTWORK")
        leaf.initial:SetTexture(MEDIA.."Capitals")
        leaf.initial:SetSize(58,58)
        leaf.initial:SetPoint("TOPLEFT",parent,"TOPLEFT",guide and 130 or 138,guide and -146 or -155)
    end
    leaf.initial:SetShown(index~=nil)
    heading:ClearAllPoints()
    if index then
        local col, row = (index-1)%4, math.floor((index-1)/4)
        leaf.initial:SetTexCoord(col/4,(col+1)/4,row/2,(row+1)/2)
        local suffix = title:sub(2)
        local size = guide and 27 or 26
        if suffix:find("\n",1,true) then size=24 end
        heading:SetText(suffix)
        heading:SetJustifyH("LEFT")
        heading:SetJustifyV("MIDDLE")
        heading:SetSize(guide and 252 or 233,61)
        heading:SetPoint("TOPLEFT",parent,"TOPLEFT",guide and 190 or 198,guide and -145 or -154)
        repeat
            if not heading:SetFont(DISPLAY,size,"") then heading:SetFont(BODY,size,"") end
            size=size-1
        until not heading.GetUnboundedStringWidth or heading:GetUnboundedStringWidth()<=heading:GetWidth() or size<19
    else
        heading:SetPoint("TOPLEFT",parent,"TOPLEFT",guide and 124 or 140,guide and -155 or -157)
        heading:SetSize(guide and 322 or 290,guide and 72 or 58)
        heading:SetJustifyH(guide and "CENTER" or "LEFT")
        heading:SetJustifyV("TOP")
        heading:SetFont(DISPLAY,guide and 28 or 25,"")
        heading:SetText(title)
    end
end

local function label(parent, text, size, x, y, width, height, color, align, display)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    if not fs:SetFont(display and DISPLAY or BODY, size, "") then fs:SetFont(BODY, size, "") end
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    fs:SetSize(width, height)
    fs:SetJustifyH(align or "LEFT")
    fs:SetJustifyV("TOP")
    fs:SetTextColor(unpack(color or INK))
    fs:SetSpacing(4)
    fs:SetText(text or "")
    return fs
end

local function line(parent, x, y, width, color, alpha)
    local texture = parent:CreateTexture(nil, "ARTWORK")
    texture:SetColorTexture(color[1], color[2], color[3], alpha or 0.35)
    texture:SetSize(width, 1)
    texture:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    return texture
end

local function tooltip(button, title, body)
    button:SetScript("OnEnter", function(self)
        if self.caption then self.caption:SetTextColor(0.65, 0.31, 0.09) end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 0.9, 0.76, 0.47)
        if body then GameTooltip:AddLine(body, 0.9, 0.86, 0.77, true) end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        if self.caption then self.caption:SetTextColor(unpack(self.ink or INK)) end
        GameTooltip:Hide()
    end)
end

local function button(parent, text, x, y, width, height, action, color, align, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    b:SetSize(width, height)
    b.ink = color or INK
    b.caption = label(b, text, size or 14, 0, 5, width, height - 5, b.ink, align or "CENTER")
    b:SetScript("OnClick", action)
    b:SetScript("OnEnter", function(self) self.caption:SetTextColor(0.65, 0.31, 0.09) end)
    b:SetScript("OnLeave", function(self) self.caption:SetTextColor(unpack(self.ink)) end)
    return b
end

local function page(parent, x, side)
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints(parent)
    -- Decorative strings are deliberately confined to each page's light centre.
    p.eyebrow = label(p, "", 10, x, 128, 310, 20, MUTED, "CENTER")
    p.title = label(p, "", 28, x - 6, 155, 322, 72, INK, "CENTER", true)
    p.rule = line(p, x + 35, 207, 240, MUTED, 0.30)
    p.sections = {}
    for i = 1, 3 do
        local y = 222 + (i - 1) * 94
        p.sections[i] = {
            heading = label(p, "", 18, x + 12, y, 298, 27, INK, "LEFT", true),
            body = label(p, "", 14, x + 12, y + 29, 298, 72, INK),
        }
    end
    p.dedication = label(p, "", 15, x + 2, 260, 306, 80, MUTED, "CENTER")
    p.sigil = label(p, "*", 62, x, 349, 310, 82, MUTED, "CENTER", true)
    p.quote = label(p, "", 16, x + 6, 440, 298, 75, MUTED, "CENTER", true)
    p.folio = label(p, "", 12, x, 534, 310, 18, MUTED, "CENTER")
    p.items = {}
    for i = 1, 6 do
        p.items[i] = label(p, "", 14, x + 5, 235 + (i - 1) * 36, 300, 30, INK)
    end
    p.noteScroll = CreateFrame("ScrollFrame", nil, p)
    p.noteScroll:SetPoint("TOPLEFT", p, "TOPLEFT", x, -230)
    p.noteScroll:SetSize(310, 272)
    p.noteScroll:EnableMouseWheel(true)
    p.noteScroll:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 35)))
    end)
    p.note = CreateFrame("EditBox", nil, p.noteScroll)
    p.note:SetSize(310, 272)
    p.note:SetFont(BODY, 15, "")
    p.note:SetTextColor(unpack(INK))
    p.note:SetMultiLine(true)
    p.note:SetAutoFocus(false)
    p.note:SetMaxLetters(650)
    p.note:SetSpacing(5)
    p.noteScroll:SetScrollChild(p.note)
    p.note:SetScript("OnCursorChanged", function(_, xOffset, yOffset, width, height)
        local top = -yOffset
        local scroll = p.noteScroll:GetVerticalScroll()
        if top < scroll then p.noteScroll:SetVerticalScroll(math.max(0, top))
        elseif top + height > scroll + 272 then p.noteScroll:SetVerticalScroll(top + height - 272) end
    end)
    p.note:SetScript("OnTextChanged", function(self, userInput)
        if userInput then
            Tome:SetNote(side, self:GetText())
            p.noteHint:SetText("Inscribed  /  " .. self:GetNumLetters() .. " of 650 characters")
        end
    end)
    p.note:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    p.note:SetScript("OnEditFocusGained", function() p.noteHint:SetText("Writing...  Escape to put down the quill") end)
    p.note:SetScript("OnEditFocusLost", function() p.noteHint:SetText("Saved in this character's grimoire") end)
    p.noteHint = label(p, "", 10, x, 515, 310, 24, MUTED, "CENTER")
    p.noteLines = {}
    for i = 1, 13 do p.noteLines[i] = line(p, x, 245 + (i - 1) * 21, 310, MUTED, 0.12) end
    return p
end

function Tome:RenderPage(p, data, side)
    p.eyebrow:SetText(data.eyebrow)
    p.folio:SetText(string.format("-  %02d  -", self:PageNumber(side)))
    p.dedication:SetText(data.dedication or "")
    p.quote:SetText(data.quote or "")
    p.sigil:SetShown(data.dedication ~= nil)
    p.rule:SetShown(data.dedication == nil)
    if side=="left" then self:ChapterHeading(p,p,data.title,true,true)
    else p.title:SetText(data.title) end
    for i, section in ipairs(p.sections) do
        local value = data.sections and data.sections[i]
        section.heading:SetText(value and value[1] or "")
        section.body:SetText(value and value[2] or "")
    end
    for i, item in ipairs(p.items) do
        item:SetText(data.checklist and data.checklist[i] and ("-   " .. data.checklist[i]) or "")
    end
    p.note:ClearFocus()
    p.noteScroll:SetShown(data.note ~= nil)
    p.note:SetShown(data.note ~= nil)
    p.noteHint:SetShown(data.note ~= nil)
    for _, rule in ipairs(p.noteLines) do rule:SetShown(data.note ~= nil) end
    if data.note then
        p.note:SetText(self.db.notes[data.note])
        p.note:SetCursorPosition(0)
        p.noteScroll:SetVerticalScroll(0)
        p.noteHint:SetText("Click the parchment to write  /  650 characters")
    end
end

function Tome:Render()
    local chapter = self.chapters[self.db.spread]
    self:RenderPage(self.left, chapter.left, "left")
    self:RenderPage(self.right, chapter.right, "right")
    self.contents:SetShown(self.db.spread == 1)
    self.previous:SetEnabled(self.db.spread > 1)
    self.previous:SetAlpha(self.db.spread > 1 and 1 or 0.25)
    self.next:SetEnabled(self.db.spread < #self.chapters)
    self.next:SetAlpha(self.db.spread < #self.chapters and 1 or 0.25)
    for i, tab in ipairs(self.tabs) do
        tab.background:SetColorTexture(i == self.db.spread and 0.40 or 0.21, 0.12, 0.08, 1)
        tab.caption:SetTextColor(unpack(GOLD))
        tab:SetAlpha(i == self.db.spread and 1 or 0.85)
    end
    self.bookmarkButton.caption:SetText(self.db.bookmark == self.db.spread and "Leaf marked" or "Mark this leaf")
    self.soundButton.caption:SetText(self.db.sound and "Sound: on" or "Sound: off")
end

function Tome:FinishTurn()
    if not self.transition then return end
    self:SetSpread(self.transition.target)
    self.transition = nil
    self.frame:SetScript("OnUpdate", nil)
    self.turningLeaf:Hide()
    self.pages:SetAlpha(1)
    self:Render()
end

function Tome:GoTo(target, instant)
    target = math.max(1, math.min(#self.chapters, math.floor(target)))
    if self.transition then self:FinishTurn() end
    if target == self.db.spread then return end
    self.left.note:ClearFocus()
    self.right.note:ClearFocus()
    if instant or not self.frame:IsShown() then self:SetSpread(target); self:Render(); return end
    self:Play("turn")
    self.transition = { elapsed = 0, target = target, forward = target > self.db.spread, swapped = false }
    self.turningLeaf:Show()
    self.frame:SetScript("OnUpdate", function(_, elapsed)
        local tr = self.transition
        if not tr then return end
        tr.elapsed = tr.elapsed + elapsed
        local progress = math.min(tr.elapsed / 0.38, 1)
        if progress >= 0.5 and not tr.swapped then
            self:SetSpread(tr.target)
            self:Render()
            tr.swapped = true
        end
        self.pages:SetAlpha(0.45 + 0.55 * math.abs(2 * progress - 1))
        local onRight = (progress < 0.5) == tr.forward
        local width = math.max(2, 377 * math.abs(math.cos(math.pi * progress)))
        self.turningLeaf:ClearAllPoints()
        self.turningLeaf:SetPoint(onRight and "LEFT" or "RIGHT", self.frame, "TOPLEFT", 500, -314)
        self.turningLeaf:SetSize(width, 480)
        self.turningLeaf.art:SetTexCoord(onRight and 0.50 or 0.123, onRight and 0.877 or 0.50, 0.111, 0.831)
        self.turningLeaf:SetAlpha(math.sin(math.pi * progress) * 0.90)
        if progress >= 1 then self:FinishTurn() end
    end)
end

function Tome:Fit()
    local scale = math.min(self.db.scale, (UIParent:GetWidth() - 28) / 1035, (UIParent:GetHeight() - 28) / 680)
    self.frame:SetScale(math.max(0.35, scale))
end

function Tome:ShowCover()
    self:FinishTurn()
    self.isOpen = false
    self.open:Hide()
    self.cover:Show()
    self.frame:Show()
    self:Fit()
end

function Tome:OpenBook()
    self.isOpen = true
    self.cover:Hide()
    self.open:Show()
    self.frame:Show()
    self:Fit()
    self:Render()
    self:Play("open")
end

function Tome:Toggle()
    if not self.frame then self:CreateBook() end
    if self.frame:IsShown() then self.frame:Hide() else self:ShowCover() end
end

function Tome:CreateBook()
    if self.frame then return end
    local f = CreateFrame("Frame", "AncientTomeFrame", UIParent)
    self.frame = f
    f:SetSize(1000, 667)
    f:SetPoint(self.db.position.point, UIParent, self.db.position.relativePoint, self.db.position.x, self.db.position.y)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:Hide()
    tinsert(UISpecialFrames, "AncientTomeFrame")
    f:SetScript("OnHide", function()
        self:FinishTurn()
        self.left.note:ClearFocus()
        self.right.note:ClearFocus()
        GameTooltip:Hide()
        self:Play("close")
    end)

    self.open = CreateFrame("Frame", nil, f)
    self.open:SetAllPoints(f)
    self.open:EnableMouse(true)
    self.open:EnableMouseWheel(true)
    self.open:SetScript("OnMouseWheel", function(_, delta)
        if not self.left.note:HasFocus() and not self.right.note:HasFocus() then
            self:GoTo(self.db.spread + (delta < 0 and 1 or -1))
        end
    end)
    local art = self.open:CreateTexture(nil, "BACKGROUND")
    art:SetAllPoints(self.open)
    art:SetTexture(MEDIA .. "OpenBook.tga")
    self.pages = CreateFrame("Frame", nil, self.open)
    self.pages:SetAllPoints(self.open)
    self.left = page(self.pages, 130, "left")
    self.right = page(self.pages, 560, "right")

    self.contents = CreateFrame("Frame", nil, self.pages)
    self.contents:SetAllPoints(self.pages)
    for i, chapter in ipairs(self.chapters) do
        local target = i
        local y = 229 + (i - 1) * 44
        local entry = button(self.contents, chapter.numeral .. "     " .. chapter.title, 565, y, 300, 40,
            function() self:GoTo(target) end, INK, "LEFT", 14)
        line(entry, 0, 35, 300, MUTED, 0.18)
    end
    label(self.contents, "Choose a chapter, or turn the corner.", 11, 560, 515, 310, 22, MUTED, "CENTER")

    self.previous = button(self.open, "<  Previous leaf", 131, 568, 180, 30,
        function() self:GoTo(self.db.spread - 1) end, GOLD, "LEFT")
    self.next = button(self.open, "Next leaf  >", 690, 568, 180, 30,
        function() self:GoTo(self.db.spread + 1) end, GOLD, "RIGHT")
    self.tabs = {}
    for i, chapter in ipairs(self.chapters) do
        local target = i
        local b = button(self.open, chapter.tab, 924, 163 + (i - 1) * 49, 78, 39,
            function() self:GoTo(target) end, GOLD, "CENTER", 12)
        b.background = b:CreateTexture(nil, "BACKGROUND")
        b.background:SetAllPoints(b)
        b.background:SetColorTexture(0.24, 0.12, 0.08, 1)
        line(b, 0, 2, 73, GOLD, 0.65)
        line(b, 0, 36, 73, GOLD, 0.45)
        tooltip(b, chapter.title, "Open chapter " .. chapter.numeral)
        self.tabs[i] = b
    end
    button(self.open, "Close cover", 128, 622, 125, 30, function() self:Play("close"); self:ShowCover() end, GOLD)
    self.bookmarkButton = button(self.open, "Mark this leaf", 285, 622, 150, 30,
        function() self:Bookmark(); self:Render() end, GOLD)
    local bookmark = button(self.open, "", 483, 594, 35, 51,
        function() self:GoTo(self.db.bookmark) end, GOLD)
    self.bookmarkRibbon = bookmark
    tooltip(bookmark, "Silken bookmark", "Return to your marked leaf. Use 'Mark this leaf' to move the bookmark.")
    self.soundButton = button(self.open, "Sound: on", 565, 622, 120, 30,
        function() self.db.sound = not self.db.sound; self:Render() end, GOLD)
    button(self.open, "Put away", 742, 622, 128, 30, function() f:Hide() end, GOLD)

    self.cover = CreateFrame("Frame", nil, f)
    self.cover:SetPoint("TOP", f, "TOP", 0, 0)
    self.cover:SetSize(440, 660)
    self.cover:EnableMouse(true)
    local coverArt = self.cover:CreateTexture(nil, "BACKGROUND")
    coverArt:SetAllPoints(self.cover)
    coverArt:SetTexture(MEDIA .. "Cover.tga")
    label(self.cover, "THE WAYFARER'S", 17, 96, 141, 280, 30, GOLD, "CENTER", true)
    label(self.cover, "Grimoire", 44, 86, 177, 300, 65, GOLD, "CENTER", true)
    label(self.cover, "A COMPANION FOR THE ROAD", 10, 94, 511, 282, 24, GOLD, "CENTER")
    local openButton = button(self.cover, "Open the tome", 118, 547, 234, 42, function() self:OpenBook() end, GOLD, "CENTER", 18)
    tooltip(openButton, "The Wayfarer's Grimoire", "Open at the last leaf you read.")
    button(self.cover, "Put away", 160, 622, 150, 28, function() f:Hide() end, GOLD, "CENTER", 12)

    local function dragHandle(parent, x, y, width)
        local drag = CreateFrame("Frame", nil, parent)
        drag:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
        drag:SetSize(width, 48)
        drag:EnableMouse(true)
        drag:RegisterForDrag("LeftButton")
        drag:SetScript("OnDragStart", function() f:StartMoving() end)
        drag:SetScript("OnDragStop", function()
            f:StopMovingOrSizing()
            local point, _, relativePoint, xOffset, yOffset = f:GetPoint(1)
            self.db.position = { point = point, relativePoint = relativePoint, x = xOffset, y = yOffset }
            f:ClearAllPoints()
            f:SetPoint(point, UIParent, relativePoint, xOffset, yOffset)
        end)
        tooltip(drag, "Move the tome", "Drag the top binding to place the book.")
    end
    dragHandle(self.open, 140, 22, 720)
    dragHandle(self.cover, 35, 40, 365)

    self.turningLeaf = CreateFrame("Frame", nil, self.open)
    self.turningLeaf:SetFrameLevel(self.pages:GetFrameLevel() + 10)
    self.turningLeaf.art = self.turningLeaf:CreateTexture(nil, "OVERLAY")
    self.turningLeaf.art:SetAllPoints(self.turningLeaf)
    self.turningLeaf.art:SetTexture(MEDIA .. "OpenBook.tga")
    self.turningLeaf:Hide()
    self:Render()
end
