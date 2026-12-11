local _, T = ...
local R = T.Registry
local chapters = {
 {id="bestiary",title="Bestiary",tab="Beasts",kind="npc",intro="Creatures, their haunts, associated quests and recorded item sources.",limit="Health and abilities are unavailable in QuestieDB. Loot references do not imply drop rates."},
 {id="armory",title="Armory",tab="Armory",kind="item",intro="Arms and armor, acquisition paths and comparisons with your equipment.",limit="A higher item level is only a candidate for inspection, not a promise of an upgrade."},
 {id="quests",title="Quest Compendium",tab="Quests",kind="quest",intro="Follow quest givers, prerequisites, objectives and rewards through the same reference leaves.",limit="Completion comes from this character's client. A missing completion flag does not prove eligibility."},
 {id="atlas",title="Atlas",tab="Atlas",kind="area",intro="Regions, creature coordinates, dungeon entrances and places you have personally marked.",limit="Transportation routes are not supplied. Historical coordinates may differ from the current world."},
 {id="professions",title="Professions",tab="Craft",kind="recipe",intro="Open your profession window to record its recipes. Follow ingredients to their sources and compare material costs.",limit="Only recipes exposed by your own profession window are recorded. Trainers and unobserved recipes require an additional licensed source."},
 {id="expeditions",title="Expedition Guide",tab="Delves",kind="dungeon",intro="Dungeon entrances, client journal encounters, and records of your own expeditions.",limit="Native journal coverage is client-dependent. Boss sections and captured loot are displayed only when the client supplies them."},
 {id="economy",title="Economy",tab="Coin",kind="item",intro="Scan Auction House favorites, follow their price history, and compare item values.",limit="Favorite prices are observed listings, not completed sales. Auctionator's cached prices are a separate optional source."},
 {id="journal",title="Character Journal",tab="Journal",kind="character",intro="Equipment, discoveries, completed quests, witnessed encounters and achievements recorded since this tome was installed.",limit="A personal record, not a reconstruction of your entire character history."},
 {id="party",title="Party Compendium",tab="Company",kind="party",intro="Your current company and a local list of linked objectives to pursue together.",limit="Only public names, classes and assigned roles are read. Remote progression and complementary ability checks are not available; nothing is broadcast."},
 {id="accountnotes",title="Account Ledger",tab="Shared",intro="Shared handwritten notes for every character on this account. Keep shopping lists, material requests and plans together.",limit="Saved locally for this WoW account."},
}
for _, chapter in ipairs(chapters) do
    R:RegisterModule({id=chapter.id,shutdown=chapter.id=="economy" and function()
        if T.AuctionHistory then T.AuctionHistory:Stop("Scan stopped: Coin chapter disabled.")end
    end or nil})
    R:RegisterChapter(chapter)
end

R:RegisterCapability({id="static-reference",module="reference",ready=function()return R:Available(T.QuestieProvider)end})
R:RegisterCapability({id="auction-price",module="economy",ready=function()return T.Bridges:ForeverAddon("Auctionator") and T.Compat:Has("Auctionator.API.v1.GetAuctionPriceByItemID")end})
R:RegisterCapability({id="recipe-observation",module="professions",ready=function()return T.Compat:Has("C_TradeSkillUI.GetRecipeSchematic")end})
R:RegisterCapability({id="map-waypoint",module="atlas",ready=function()return T.Compat:Has("C_Map.SetUserWaypoint")end})

function T:CollectInitial()
    if R:Enabled("armory") then self.Live:Equipment() end
    if R:Enabled("quests") then self.Live:Quests() end
    if R:Enabled("atlas") then self.Live:Location() end
    if R:Enabled("party") then self.Live:Party() end
    if R:Enabled("expeditions") then self.Bridges:SurveyJournal() end
end
