# Source inventory and reuse decisions

Reviewed 2026-12-09. An upstream Forever label is evidence of intended targeting,
not evidence that this grimoire adapter works in the actual installed client.
No third-party addon is merged into AncientTome or hidden behind its interface.

| Source | Version / evidence | License reviewed | Decision |
|---|---|---|---|
| [ForeverDB](https://foreverdb.net/addon) | Native Forever companion; public page describes 0.57.22 | No reusable source license established from official materials | No copied code/data or undocumented internal access. Reconsider if a licensed provider API is published. |
| [QuestieDB](https://github.com/Questie/QuestieDB) | 1.1.11, commit `3544060832c89501431f34cad50f08a036cb137c`; official Forever-only TOC 16001; consumer contract 1 | Mixed historical rights; GPLv3 consent for named contributors; root license explicitly describes uncertainty | Selected initial source as an unmodified, separately installed dependency. Original adapter uses the documented public Entity and Support APIs. No data or provider code redistributed in our ZIP. |
| [Questie](https://github.com/Questie/Questie) | Current project delegates database access to QuestieDB | Same historical licensing concern | Questie's UI, tracking and automation are not needed. Consume standalone QuestieDB instead. |
| [AtlasLoot Continued](https://www.curseforge.com/wow/addons/atlasloot-continued) | Forever 13061 release observed; current project updated Dec 8 | Current page says All Rights Reserved; older Forever project/release pages say GPLv2 | Inconsistent coverage. No extraction or bundling until the exact file license and schema are resolved. Native encounter API and personal records are used instead. |
| [TomTom](https://www.curseforge.com/wow/addons/tomtom/source) | v4.5.0-release explicitly lists Forever; source at repos.curseforge.com/wow/tomtom | All Rights Reserved | Optional AddWaypoint interoperability only; no copied arrow, navigation algorithm or libraries. Native waypoint fallback. |
| [Auctionator](https://www.curseforge.com/wow/addons/auctionator) | Current package lists Forever; advertised GitHub wiki unavailable during review | Current project says All Rights Reserved | Optional version-1 price/age API only, guarded by presence and TOC targeting. No database copying, scans, purchases or pricing algorithm import. Adapter remains pending live verification. |
| [Forever Dungeon Journal](https://www.curseforge.com/wow/addons/forever-dungeon-journal) | Forever 1.60.1, updated Sep 30 | All Rights Reserved | No copied mechanics, journal data or UI. Native public encounter records only. |
| [ericosg/wow-forever-addons](https://github.com/ericosg/wow-forever-addons) | `46e264cf7a7ef9c6ac8f04e9e047e3a82965691e`; CharacterJournal and ForeverDevKit report client tests | MIT | Adapted narrowly: read-only error snapshots, secret-safe inspection and event-driven profession collection pattern. MIT notice retained in THIRD_PARTY.txt. No whole addon embedded. |
| [Thunderz96/forever-addon-kit](https://github.com/Thunderz96/forever-addon-kit) | `8dc297689059dd204bf8663a05aaa36d6a628b76`; September beta baseline | MIT | Research reference for event-registration failures and modern API pitfalls. No legacy shim copied; older observations are not treated as current validation. |
| [matejkadlec/forever-addons](https://github.com/matejkadlec/forever-addons) | Native Forever collection reviewed Dec 9 | First-party code All Rights Reserved; per-component exceptions | No first-party code, data or algorithms copied. Existing third-party exceptions do not license the whole repository. |
| [Blizzard UI reference mirror](https://github.com/reckhou/WoWBlzCode) | Forever API index corresponding to installed 1.60.1.71309 | Blizzard-owned UI export | API/signature research only. No Blizzard assets redistributed. |

QuestieDB archive SHA-256:
`9979b01bb91ea430cd3492736a271608dab6021102e54c887b5112a2c382fc4f`

The official release was downloaded for local testing and separate installation.
Its source license, GPL text and provenance remain in its own folder. Download:
https://github.com/Questie/QuestieDB/releases/tag/v1.1.11

## Data semantics audited

- Use QuestieDB.Get, not GetRaw: preserve Forever corrections and locale.
- Baked flavor uses TOC `X-Flavor`; ModeIndicator.expansion is nil in baked mode.
- AreaID and UiMapID are distinct. Preserve zero coordinates; ignore -1 instance
  sentinels. Do not reapply Era-to-Forever transformations to converted data.
- Some provider support routes are historical compatibility references. A known
  map is not proof that an entrance is accessible. Treat routes as reference data.
- Never display deprecated NPC health placeholders as statistics.
- `nextQuestInChain` is a scalar supersession relationship, not an array of rewards.
- Quest rewards and NPC loot require reverse item relationships, evaluated lazily.
- Provider tables stay provider-owned. The grimoire saves player notes and bounded
  observations, not a second static database.

Native encounter schema was checked against:
https://github.com/reckhou/WoWBlzCode/blob/master/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterJournalDocumentation.lua
and Blizzard_EncounterJournal/Mainline/Blizzard_EncounterJournal.lua in the same
Forever export. No Blizzard implementation code was copied. Journal encounter
IDs and ENCOUNTER_END encounter IDs use separate entity namespaces. Journal
selection and filters are never changed by the bridge.

Auctionator API v1 signature also corroborated by a native Forever consumer:
https://github.com/masterred92/DwarfExplorersBible
TomTom AddWaypoint(map,x,y,options) is an optional method call, with a native map
waypoint fallback. Both bridges additionally require installed Interface 16001
metadata and method probes; this gate is not a substitute for live acceptance.

## 0.3.0 source audit

Accepted: ReagentSkillTips 1.9.0, interface 16001, MIT.
Repository: https://github.com/megasejfar/ReagentSkillTips
Pinned revision: 5ac8bd081aff23131bd112d5e74fbcfa68fc3b0f
Data.lua blob: f205da4ffb708520af52935c95116948b420e052
Audited input SHA256 (LF UTF-8):
425891b28949e5b9d4da8f757d8d638b8eacd64c3616aafc6794bcd223b6bf75
Its embedded data notice attributes LibProfessionDB v1.10.1, Copyright (c) 2026
Pimptasty, MIT. The host project is Copyright (c) 2026 Fenthras, MIT. Both full
notices are in THIRD_PARTY.txt. The source identifies Forever 1.60.1.70938 for
recipes, 1.60.1.71139 for later skill/output metadata; only reagent-to-profession
membership was extracted. No skill levels, prices or recipe executable code were
imported. No complete third-party UI or database is bundled.

Reproduce: fetch Data.lua at the pinned commit into work/research/
ReagentSkillTips-Data.lua, then node work/build-crafting-index.cjs. --check compares
the generated index with the shipped file. The parser extracts numeric reagent
IDs and profession groups without executing downloaded Lua.

Not incorporated: Crafting Uses and Profession Tooltip carry All Rights Reserved
notices. KW Reagent Uses' CurseForge MIT label conflicts with its current GPL-3.0
repository, whose history explains cmangos-derived data; no part was imported.

Tooltip API reviewed in the Forever Blizzard export, not assumed from Classic:
https://github.com/reckhou/WoWBlzCode/blob/master/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua
Blob ce3e99f7754d3028127c35ad11b56d2607853b61: AddTooltipPostCall callback receives
(tooltip, tooltipData) after native lines and before Show. The implementation
uses this public post-hook, with safe ID access, bounded output, and duplicate
line checks. C_Item.GetItemInfo's 11th return is per-item vendor sell value.
Profession observation uses GetBaseProfessionInfo.professionName from the Forever
TradeSkillUI API (documentation blob a1a31106a1d600addccfbd27a559b69a4777f2ef).

## 0.4.0 area planner audit (2026-12-11)

The requested comparison addon is [OneForAll Forever](https://www.curseforge.com/wow/addons/oneforall-forever).
It was reviewed for feature context only. No OneForAll code, UI, or database was
imported; it is not a dependency. The new planner is original Ancient Tome code
reading the existing optional QuestieDB 1.1.11 Forever public contract.

QuestieDB public fields used: Quest zoneOrSort, objectives, triggerEnd,
startedBy, preQuestGroup, preQuestSingle, parentQuest, exclusiveTo, requiredLevel,
questLevel, requiredRaces and requiredClasses; NPC/Object spawns; Item class,
npcDrops and objectDrops. ZoneDB support supplies dungeons and area/subzone
mapping tables. Numeric mapping strings are parsed as data, never executed.

[Questie's prerequisite reader](https://github.com/Questie/Questie/blob/master/Database/QuestieDB.lua)
was checked to verify signed ALL semantics: a negative entry requires that exact
quest complete, while a positive ALL entry may be fulfilled by a completed
exclusive alternative. Negative does not mean active. ONE lists require any
one completion; the separate parentQuest field expresses an active parent.
Only the semantics were referenced; no implementation was copied.

`work/verify-area-data.cjs` reads the locally installed baked metadata without
copying the database into this distribution. It executes the planner against
6106 stored quests: RFC quests 5722, 5723, 5724, 5725, 5728 and 5761; prerequisite
steps 5726 and 5727. This check excludes client dynamic corrections and is not
a claim of exhaustive current server coverage or live compatibility.

## 0.5.0 favorites scan API audit (2026-12-11)

Reviewed the [Forever AuctionHouse API export](https://github.com/reckhou/WoWBlzCode/blob/main/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_APIDocumentationGenerated/AuctionHouseDocumentation.lua):
SearchForFavorites, favorites availability/membership, GetBrowseResults,
HasFullBrowseResults, RequestMoreBrowseResults, throttling readiness, and browse
update/added/failure events. BrowseResultInfo exposes itemKey, totalQuantity and
minPrice; ItemKey preserves level, suffix and pet species alongside item ID.

[Native favorites query/UI context](https://github.com/reckhou/WoWBlzCode/blob/main/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseFrame.lua),
blob `4f7674bc9a3f0d19ed146c6d0c45961d14289c50`, was checked for QueryAll and
SearchForFavorites behavior, including its early return before sort data loads.
[Native minimum-price display](https://github.com/reckhou/WoWBlzCode/blob/main/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseTableBuilder.lua),
blob `f744184084498fa6ade8d9e6bce043c0ff35459d`, displays minPrice directly and
shows unavailable when totalQuantity is zero. The addon records this exact metric
without relabeling it as completed sales or assuming an item-stack conversion.
The browse-results reader (blob `4cf56254e870f64e26d5f18d96233674f0a5f91d`)
was checked for separate initial and appended result batches.

No Blizzard implementation or artwork is bundled. References are kept only in
the ignored development reference folder. New scanning/history/chart code is
original. No additional third-party database or dependency was introduced.

## 0.5.1 market identity (2026-12-13)

The [Forever API change notes](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes/notes)
describe the removal of realm information. The scanner reads the public
[game rules](https://warcraft.wiki.gg/wiki/API:C_GameRules.IsGameRuleActive)
for PvP, RP and Hardcore, including the combination of RP and PvP. Missing
rule answers leave the market unidentified. The scanner can then store prices
on the current character without guessing a shared market.

## 0.6.0 equipment comparison

The separately installed [QuestieDB Forever](https://github.com/Questie/QuestieDB/releases/tag/v1.1.11)
provides item IDs, classes and required levels through its public Item API.
The [Forever UI reference](https://github.com/reckhou/WoWBlzCode) was used to
check item loading, player eligibility, inventory and tooltip signatures.
Ancient Tome requests the live item links and numeric stats from the game.
No item catalog or client artwork is included in this feature.

## 0.7.0 faction scope and initials

The installed QuestieDB 1.1.11 public API exposes `Enum.factionRaceMasks`,
`requiredRaces`, `friendlyToFaction`, reward quests, drops and vendors.
The [Questie Forever development notes](https://github.com/Questie/Questie/blob/master/docs/forever-development.md)
describe the two Skyborne bits above the normal 32-bit mask. The addon compares
the full numbers. Faction-specific vendors and quests describe acquisition.
An explicit restriction from the [item tooltip](https://warcraft.wiki.gg/wiki/API_C_TooltipInfo.GetHyperlink)
takes priority.

The Capitals texture contains seven typeset ornaments. The panel borders,
leaves, color washes and gold detailing are drawn by the build script. The
letterforms use Old English Text MT installed on the build machine.

## 0.8.0 Auction Ledger tooltips

Prices come from the existing saved favorites scans for the active market.
The [tooltip data fields](https://warcraft.wiki.gg/wiki/Struct_TooltipData)
provide an item ID and, when available, a GUID or hyperlink. The native
inventory key can identify an owned item. For other links the addon reads
the signed [item suffix](https://warcraft.wiki.gg/wiki/ItemLink) and checks
the level against the stored variants. Hovering never sends a market search.

## 0.9.0 Dungeon loot

The directory follows the [Forever dungeon list](https://warcraft.wiki.gg/wiki/Wowf)
and groups wings under their parent dungeon. [QuestieDB Forever 1.1.11](https://github.com/Questie/QuestieDB/releases/tag/v1.1.11)
supplies the names, dungeon groups, spawns, quest objectives and item source
relationships at runtime. The client provides item quality and tooltips.
Dungeon rewards include both factions and all recorded choices. The reader
does not have to be eligible for an item for it to appear.

[Forever Drop Tables](https://github.com/valcheffnet/DropTables/tree/4034df275d89d775b227ca96c16a8186f7e01f5a)
contributes positive player reports for creature drops. The derived numeric
table excludes skinning and player identifiers. See the
[data license and attribution](../REPORTED-DROPS-LICENSE.txt). A source found
only through these reports carries an asterisk. The data may contain errors
or omit items. There are no inferred drop chances.

Some Forever bosses lack instance locations or have only outdoor coordinates.
The following encounter rosters informed the NPC ID corrections in
`Data/DungeonLoot.lua`. The loot lists still use the source relationships above.

- [City of Dalaran](https://www.wowhead.com/forever/dungeon-journal/city-of-dalaran/fel-ancient)
  and [Excavation Site](https://www.wowhead.com/forever/dungeon-journal/excavation-site-wetlands/saltspine)
- [The Drowned City](https://www.warcrafttavern.com/forever/guides/the-drowned-city/)
  and [Krol'dok Stronghold](https://www.icy-veins.com/wow-forever/kroldok-stronghold-guide)
- [The Shaper's Terrace](https://hyjal.cc/dungeons/shapers-terrace),
  [optional bosses](https://mobalytics.gg/wow-forever/dungeons/the-shaper-s-terrace-complete-dungeon-guide-uncas)
  and [shared drops](https://www.icy-veins.com/wow-forever/shapers-terrace-guide)

The Shaper's Terrace quest category is 16985 and the instance is 16667.
The reference lacks some reward links for [Digestible Research](https://playfulls.com/quest/95790-digestible-research),
[Essence of Seeping Slimes](https://playfulls.com/quest/97049-essence-of-seeping-slimes)
and [The Dark Crystal](https://playfulls.com/quest/95926-the-dark-crystal).
The addon supplies those item IDs and combines duplicate sources.
