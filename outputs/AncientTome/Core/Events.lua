local _, T = ...
local C,R=T.Compat,T.Registry
local function message(value)DEFAULT_CHAT_FRAME:AddMessage("|cFFD1A65CAncient Tome|r  "..C:Plain(value))end
function T:StartCompendium()
    AncientTomeAccount=self.Persistence:Initialize(AncientTomeAccount)
    self.Diagnostics:Initialize();R:Initialize()
    if self.Launcher then C:Guard("launcher",self.Launcher.Create,self.Launcher)end
    if self.ItemTooltips then C:Guard("item-tooltips",self.ItemTooltips.Initialize,self.ItemTooltips)end
    if self.AuctionHistory then C:Guard("auction-history",self.AuctionHistory.Initialize,self.AuctionHistory)end
    local frame=CreateFrame("Frame");self.eventFrame=frame
    local events={"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED","PLAYER_EQUIPMENT_CHANGED","QUEST_LOG_UPDATE","QUEST_TURNED_IN","ZONE_CHANGED_NEW_AREA","TRADE_SKILL_SHOW","TRADE_SKILL_LIST_UPDATE","TRADE_SKILL_DATA_SOURCE_CHANGED","TRADE_SKILL_CLOSE","GROUP_ROSTER_UPDATE","ENCOUNTER_END","ACHIEVEMENT_EARNED","PLAYER_LEVEL_UP","ITEM_DATA_LOAD_RESULT","ADDON_LOADED","PLAYER_LOGOUT","DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED"}
    for _,event in ipairs(events)do C:Register(frame,event)end
    frame:SetScript("OnEvent",function(_,event,...)
        if not C:IsSafe({...})then return end
        C:Guard("event:"..event,self.HandleCompendiumEvent,self,event,...)
    end)
end

function T:HandleCompendiumEvent(event,...)
    local first,second,third,fourth,fifth=...
    local live=self.Live
    if event=="ITEM_DATA_LOAD_RESULT" then
        self.Equipment:Loaded(first,second)
        self.DungeonLoot:Loaded(first,second)
    elseif event=="PLAYER_EQUIPMENT_CHANGED" or event=="PLAYER_LEVEL_UP" or event=="PLAYER_ENTERING_WORLD" then
        self.Equipment:Changed(event)
    end
    if event=="PLAYER_LOGIN"or event=="PLAYER_ENTERING_WORLD"then
        self:CollectInitial()
        if self.Launcher then self.Launcher:Apply()end
    elseif (event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED")and self.Launcher then self.Launcher:Apply();self:SyncOptions()
    elseif event=="PLAYER_REGEN_ENABLED"then live:Resume();self.Logic:Resume();self.Equipment:Resume()
    elseif event=="PLAYER_EQUIPMENT_CHANGED"and R:Enabled("armory")then live:Queue("equipment",live.Equipment)
    elseif event=="QUEST_LOG_UPDATE"and R:Enabled("quests")then live:Queue("quests",live.Quests)
    elseif event=="ZONE_CHANGED_NEW_AREA"then
        if R:Enabled("atlas")then live:Queue("location",live.Location)end
        if R:Enabled("expeditions")then self.Bridges:SurveyJournal()end
    elseif event=="GROUP_ROSTER_UPDATE"and R:Enabled("party")then live:Queue("party",live.Party)
    elseif (event=="TRADE_SKILL_SHOW"or event=="TRADE_SKILL_LIST_UPDATE"or event=="TRADE_SKILL_DATA_SOURCE_CHANGED")and R:Enabled("professions")then
        live:Queue("recipe-request",live.Profession)
    elseif event=="TRADE_SKILL_CLOSE"then
        live.professionSerial=(live.professionSerial or 0)+1
        if live.jobs.profession then live.jobs.profession:Cancel();live.jobs.profession=nil end
    elseif event=="QUEST_TURNED_IN"and R:Enabled("journal")and type(first)=="number"then
        local entity=R:Get("quest:"..first)
        self.Persistence:Journal("Quest completed",entity and entity.title or ("Quest "..first),"quest:"..first)
        R:Invalidate()
    elseif event=="ENCOUNTER_END"and R:Enabled("expeditions")and type(first)=="number"then
        local e={key="encounter:"..first,kind="encounter",id=first,title=second,source="Your encounter event",facts={{"Outcome",fifth==1 and "Victory"or "Attempt ended"},{"Difficulty ID",third},{"Group size",fourth}},relations={}}
        local map=C:Call("C_Map.GetBestMapForUnit","player");if map then R:Link(e,"Witnessed in","map",map)end
        self.Persistence:Remember(e)
        if R:Enabled("journal")then self.Persistence:Journal("Encounter",second,e.key)end
        R:Invalidate()
    elseif event=="ACHIEVEMENT_EARNED"and R:Enabled("journal")and type(first)=="number"then
        local _,name=C:Call("GetAchievementInfo",first)
        local e={key="achievement:"..first,kind="achievement",id=first,title=name or ("Achievement "..first),facts={{"Progress","Earned during this session"}},relations={},source="Your achievement event"}
        self.Persistence:Remember(e);self.Persistence:Journal("Achievement",e.title,e.key);R:Invalidate()
    elseif event=="PLAYER_LEVEL_UP"and R:Enabled("journal")then self.Persistence:Journal("Level gained","Reached level "..tostring(first),"character:self")
    elseif event=="ITEM_DATA_LOAD_RESULT"then live.items[first]=nil;R:Invalidate()
    elseif event=="ADDON_LOADED"and (first=="QuestieDB"or first=="Auctionator"or first=="TomTom")then R:Invalidate()
    elseif event=="PLAYER_LOGOUT"then self.Diagnostics:SnapshotErrors()end
    if (event=="QUEST_LOG_UPDATE" or event=="QUEST_TURNED_IN" or event=="PLAYER_REGEN_ENABLED")
        and self.Logic.current.mode=="areaquests" and self.areaPlan and self.knowledgeMode
        and self.frame and self.frame:IsShown() and not C:InCombat() then self:RenderKnowledge(true)end
end

function T:CompendiumCommand(command,value)
    local route
    if command=="options" or command=="config" then route={mode="options"}
    elseif command=="account" or command=="shared" then route={mode="chapter",chapter="accountnotes"}
    elseif command=="area" then route={mode="areas",query=value}
    elseif command=="loot" then route={mode="dungeons",query=value or ""}
    elseif command=="auctions" or command=="prices" then route={mode="auctions"}
    elseif command=="gear" then self.Equipment:Open();return true
    elseif command=="icon"and value=="reset"then self.Launcher:Reset();self:SyncOptions();return true
    elseif command=="index"then route={mode="index"}
    elseif command=="search"then route={mode="search",query=value}
    elseif command=="entry"then route={mode="entity",key=value}
    elseif command=="chapter"then route={mode="chapter",chapter=value}
    elseif command=="marks"then route={mode="bookmarks"}
    elseif command=="diagnostics"then route={mode="diagnostics"}
    elseif command=="modules"then route={mode="settings"}
    elseif command=="guide"then
        if not self.frame then self:CreateBook()end
        self:CreateKnowledge();self:ShowFieldGuide();return true
    elseif command=="filter"then
        route={mode="search",query=""}
        for key,val in value:gmatch("(%w+)=([^%s]+)")do
            if key=="kind"or key=="status"then route[key]=val
            elseif key=="source"then route.provenance=val
            elseif key=="min"then route.minLevel=tonumber(val)
            elseif key=="max"then route.maxLevel=tonumber(val)
            elseif key=="name"then route.query=val end
        end
    elseif command=="annotate"then
        local key=self.Logic.current.key
        if key then self.db.entryNotes[key]=value~="clear"and value:sub(1,650)or nil;self:RenderKnowledge(true)
        else message("Open an entry before inscribing marginalia.")end
        return true
    elseif command=="place"then
        local ok,key=self.Live:RecordPlace(value)
        if ok then route={mode="entity",key=key}else message(key);return true end
    elseif command=="capture"then message(self.Bridges:CaptureJournalLoot().." journal loot references recorded.");return true
    elseif command=="enable"or command=="disable"then
        if not R:SetEnabled(value,command=="enable")then message("Unknown module. Use /tome modules.")
        elseif command=="enable"then self:CollectInitial()end
        if self.knowledge then self:RenderKnowledge(true)end;return true
    elseif command=="report"then
        self.Diagnostics:SnapshotErrors()
        for line in self.Diagnostics:Report():gmatch("[^\n]+")do message(line)end
        return true
    elseif command=="help"then
        message("Left-click the floating tome to open it; right-click for options. /tome options; /tome icon reset restores a hidden icon.")
        message("Compendium: /tome index, search <name>, entry <kind:id>, chapter <id>, guide, marks, modules, diagnostics, report.")
        message("/tome account opens shared notes. /tome area <zone or dungeon> gathers destination quests and prerequisite chains.")
        message("/tome loot [dungeon] opens Rare or better drops and quest rewards in the Atlas.")
        message("/tome auctions opens favorite price history. Visit an auctioneer and click Scan favorites to record prices.")
        message("/tome gear checks gear within two required levels and compares every slot.")
        message("/tome filter kind=quest min=10 max=20 status=active source=static; /tome place <name>; /tome annotate <text>; /tome capture.")
        return false
    else return false end
    self:OpenKnowledge(route);return true
end
