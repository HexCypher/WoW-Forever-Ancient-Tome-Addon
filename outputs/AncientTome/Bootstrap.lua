local addonName, Tome = ...
_G.AncientTome = Tome
BINDING_HEADER_ANCIENTTOME = "Ancient Tome"
BINDING_NAME_ANCIENTTOME_TOGGLE = "Open / put away the grimoire"

local function message(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cFFD1A65CAncient Tome|r  " .. text)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:RegisterEvent("UI_SCALE_CHANGED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == addonName then
        AncientTomeDB = Tome:Initialize(AncientTomeDB)
        if Tome.StartCompendium then Tome:StartCompendium() end
        SLASH_ANCIENTTOME1 = "/tome"
        SLASH_ANCIENTTOME2 = "/grimoire"
        SlashCmdList.ANCIENTTOME = function(input)
            local command, value = string.match(input or "", "^%s*(%S*)%s*(.-)%s*$")
            command = string.lower(command or "")
            if Tome.CompendiumCommand and Tome:CompendiumCommand(command,value) then return end
            if command == "help" then
                message("/tome - show the cover or put away the book")
                message("/tome open - read the last leaf; /tome notes - write in the blank leaves")
                message("/tome scale 1 - size from 0.65 to 1.25; /tome reset - centre the book")
                message("Turn leaves with the mouse wheel or page corners. Escape puts the book away.")
                return
            end
            if not Tome.frame then Tome:CreateBook() end
            if command == "scale" then
                local scale = tonumber(value)
                if not scale or scale < 0.65 or scale > 1.25 then message("Choose a scale from 0.65 to 1.25."); return end
                Tome.db.scale = scale
                Tome:Fit()
            elseif command == "reset" then
                Tome.db.scale = 1
                Tome.db.position = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 0 }
                Tome.frame:ClearAllPoints()
                Tome.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
                Tome:Fit()
            elseif command == "open" then
                Tome:OpenBook()
            elseif command == "notes" then
                Tome:OpenBook()
                Tome:GoTo(#Tome.chapters, true)
            elseif command == "" then
                Tome:Toggle()
            else
                message("Unknown command. Try /tome help.")
            end
        end
        message("Your grimoire awaits. Type /tome to open its cover.")
        events:UnregisterEvent("ADDON_LOADED")
    elseif Tome.frame then
        Tome:Fit()
    end
end)
