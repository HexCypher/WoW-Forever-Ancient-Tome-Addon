# Development manifest

## Milestone 1 — baseline and audit
Complete: source and installed-client audit; baseline commit; license/source
inventory; five-layer architecture. Current target 1.60.1.71309 / interface 16001.

## Milestone 2 — registry and Quest Compendium proof
Implemented: module isolation, optional provider contract, typed entity keys,
quest prerequisites/givers/objectives, item acquisition links, incremental reverse
rewards and creature loot, contextual universal search, history and persistence
migration, diagnostic records. 41 original behavior assertions and 44 new core
assertions pass in the offline harness. This does not establish client compatibility.

## Client acceptance
Pending. The runtime diagnostic facility records build, interface, Lua version,
missing APIs, failed event registrations, module initialization failures and
grimoire Lua errors. Only actual observed feature tests may be marked verified.

## Dependencies
AncientTome remains usable alone. QuestieDB 1.1.11 Forever supplies broad static
reference content when installed. TomTom and Auctionator are optional API bridges.
No complete third-party addon, API shim or static database is embedded.

## Current limits / expansion gates
No guessed creature health, class weights, drop probabilities, travel times,
trainer inventory, boss mechanics or cross-player quest completion. Exact data
coverage belongs to the selected source and is displayed as such. Unknown facts
remain unknown. Additional licensed providers can register without presentation changes.

Technical debt: localization of original prose; provider-specific coverage tests;
measured real-client heap/latency; more than one client build; exact equipment
variant comparisons; fuller profession acquisition and encounter datasets.

## Milestone 3 — shared presentation and live chapters
Implemented all nine chapter entry points on the original art, paginated inked
references, source labels, tooltips, bookmarks, history, marginalia, contextual
filters, module switches and the original field guide. Live collectors cover
quest log, equipped items, public roster, visited maps, profession-window recipes,
quest completions, encounters, achievements and levels. Native waypoint support,
read-only journal sections/current-filter loot, equipment stat differences and
optional Auctionator/TomTom API bridges are implemented.

Validation: 41 original + 44 core + 33 integration assertions = 118. All 15 Lua
files parse as 5.1; all 16 TOC assets exist. This is offline validation, not module
compatibility certification. See CLIENT-ACCEPTANCE.md for observed live coverage.

## Implemented scope by chapter
| Chapter | Implemented | Unavailable or still gated |
|---|---|---|
| Bestiary | Source levels, locations, quests, reverse loot/vendor links | Health, abilities, drop probabilities |
| Armory | Required-level search, slot and readiness filters, equipped links, stat changes and sources | Class scoring, set effects, random rolls and some restrictions |
| Quests | Chains/prerequisites, objectives, givers, rewards, live completion | Provider omissions, complete eligibility evaluation |
| Atlas | Source regions/entrances, discoveries, personal points, waypoints | Transportation graph and travel times |
| Professions | Observed recipes, ingredients/output links, estimated costs | Trainers and unobserved profession catalogs |
| Expeditions | Source entrances, native map encounters/sections, current-filter loot, witnessed outcomes | Client journal gaps; no copied AtlasLoot data |
| Economy | Vendor values, optional cached auction prices/age, material estimates | Scanning, trades, profit projections, market history |
| Journal | Character/equipment, new milestones and discoveries | Historical reconstruction |
| Party | Public names/classes/roles, linked local goals | Synchronization, remote progress, ability recommendations |

## Performance and persistence limits
No idle OnUpdate or polling is introduced. Search is cancellable and pauses in
combat, with 120 records per timer batch and 300 returned matches. Reverse loot
is 40 items per batch, capped at 300 links. Profession collection is 30 recipes
per batch. Frames are reused; entity cache is 256 entries; history is 60 routes.
Source datasets remain owned by QuestieDB. Saved discoveries are capped at 1500.
Module switches stop further collection and hide the chapter; saved discoveries
are intentionally retained for links from other chapters. Reference, economy,
waypoint and profession capabilities can be queried through the registry.

Remaining debt: live measurement of index latency and memory; finer provider
schema and capability coverage; localization; robust newest-discovery retention
when many recipes share a timestamp; complete quest eligibility evaluation;
optional-provider live acceptance; automated generation of a new offline preview.

## 0.3.0 — floating launcher, options, and item-use annotations

Implemented 2026-12-09:
- Floating miniature of the existing cover; left-click toggles the tome, right-click
  opens a parchment options spread. Unlocked dragging saves normalized position.
- Icon size (24–128), horizontal/vertical position, visibility, drag lock and reset.
  Changes apply immediately per character. Resolution changes clamp to the screen.
- Options link beside Ledger; /tome options and /tome icon reset remain available
  when the icon is hidden. Existing notes, bookmarks and chapter settings migrate.
- Item tooltip annotations for quest uses, crafting professions, vendor sell value
  per item; master and individual switches. Covers native bag/inventory/merchant
  tooltips and clicked chat item links through the modern item-tooltip callback.
- Compact reference of 588 materials derived from 2511 Forever recipes, with both
  MIT notices retained. Personal recipe observations add uses, including alternatives.
- Quest rewards alone do not imply quest usage. QuestieDB supplies objective/source
  references. Unknown sell prices are omitted; zero is shown as no sell value.
- Addon scan tooltips, secret IDs, forbidden tooltips and combat are skipped. No
  gameplay actions, global error-handler replacement, or continuous polling added.

Validation: 165 simulated assertions (41 original, 44 core, 33 prior integration,
47 launcher/tooltip), all 19 Lua files parse as 5.1, all 20 TOC files exist. The
static index reproduces exactly from the pinned source; Boar Ribs -> Cooking is
checked. Installed client manifest now reports 1.60.1.71346. In-game validation of
these additions is pending the user's manual /reload and checks.

Known limits: bundled profession membership reflects an older Forever data
snapshot (1.60.1.70938), not a claim of exhaustive current crafting coverage.
Profession names in the compact static reference are English. The tooltip is
intentionally a shortlist (up to four professions, plus a remaining count).
Annotation toggles take effect on the next tooltip rebuild/re-hover. The launcher
retains the book's cover-first toggle behavior. No new third-party addon required.

## 0.4.0 — account ledger and destination quest planner

Implemented 2026-12-11:
- Shared chapter / `/tome account` / `/tome shared`: two scrollable parchment
  editors with 8000 characters each. Autosave into `AncientTomeAccount.notes`;
  account schema 2 preserves existing settings, character notes and marginalia.
  Focus is released when navigating, closing the cover or hiding the book.
- `/tome area <name>` and planner links in Quests, Atlas, Delves and area/dungeon
  entries. Destination-name, area-ID and initialism lookup; explicit RFC alias.
- Destination membership uses positive zone tags, dungeon alternate IDs,
  subzones, objective NPC/object spawns, class-12 quest-item sources and event
  coordinates. Dungeon entrance regions and generic crafting materials alone
  do not qualify. Instance coordinate sentinels still count as membership.
- Lists pickup names/regions, level requirements, current-character quest flags,
  and clickable quest detail pages. ALL / ONE prerequisite groups and active
  parent quests stay distinct. Signed ALL references require exact completion;
  positive ALL references also accept completed exclusive alternatives.
- Recursive earlier steps are deduplicated with cycle protection. Plans include
  every recorded faction/class branch; no full eligibility solver is claimed.
  All / Outstanding / Active / Completed filters apply to both lists. Visible
  progress refreshes on quest events outside combat or by explicit refresh.
- Scans yield every 20 quests, cancel on navigation/close, pause in combat and
  resume from the existing event. Limits: 600 destination results and 600 queued
  prerequisite IDs, with an explicit incomplete-list message. Only the current
  plan lives in memory; provider data is not copied to SavedVariables.

Validation: `node work/validate-compendium.cjs` passes 212 simulated assertions
(41 original, 44 core, 34 integration, 47 launcher/tooltip, 46 shared/planner),
21 Lua files parse as 5.1 and 22 manifest files exist; original art remains intact.
`node work/verify-area-data.cjs` independently reads the installed QuestieDB
1.1.11 Forever baked metadata and executes the actual planner: 6106 quests in
306 batches, six RFC quests (5722, 5723, 5724, 5725, 5728, 5761) and two earlier
Hidden Enemies steps (5726, 5727). It does not execute client dynamic corrections
or establish live compatibility. The checker reads data in place and distributes
none of it. User elected to perform the in-game check manually.

Limits: no account-wide automatic quest completion tracking, no cross-computer
note synchronization or simultaneous-client merge; normal WoW logout/reload
flushes shared notes to disk. Known quest references can still lag server changes.
Repeatable quest usefulness is not inferred from a completion flag. Missing
source records, hidden/event restrictions and generic material turn-ins may
require additional checking in game.

## 0.5.0 — Auction House favorite price history

Implemented 2026-12-11:
- Coin -> Favorites & price history, `/tome auctions` and `/tome prices`.
  Uses the native starred favorites, not compendium bookmarks or another addon's
  shopping lists. Clicking Scan favorites at an auctioneer starts a fresh query.
- Native favorites minimum price, quantity and observation time; explicit
  unlisted/unknown states. No division by quantity or claim of completed sales.
  No cached Auctionator values are passed off as a fresh scan.
- Account schema 3 adds `auctions.markets` without changing notes/settings.
  Markets are partitioned by normalized realm and faction; keys preserve itemID,
  itemLevel, signed itemSuffix and battlePetSpeciesID. Market selector and name/ID
  search work outside the Auction House. Old favorites remain as historical data.
- Every completed scan adds observations; identical timestamps replace only
  that timestamp. Limits: 240 samples/item, 180-day lookback, 250 item variants
  per market and 12 markets. No automatic deletion to make room for a new market
  or variant; the UI reports capacity and offers confirmed per-item forgetting.
- Item history has dated observations, availability/quantity, low/high/arithmetic
  snapshot mean and first-to-last priced change. Charts use actual timestamps,
  show gaps for unlisted/unknown records, and reuse native line/texture objects.
- A fresh favorites browse query plus bounded pagination (30 pages maximum),
  without per-item search spam. Uses native QueryAll when present to keep its
  search context correct, and verifies that the public query actually fired.
- Secure post-hooks detect other searches. Native readiness events resume
  throttled work; no idle polling, periodic scanning or global error-handler
  replacement. A short scheduled step allows native event handlers to finish.
  A 30-second deadline and 15-second start cooldown bound stalled/repeated work.
- No partial-result history commit. AH close/disable, favorites mutation, combat,
  another query, failure/drop, module shutdown or invalid timestamps terminate
  the scan. A pending earlier browse must finish before a new scan starts.

Validation: `node work/validate-compendium.cjs` passes 291 simulated assertions
(212 prior + 79 auction), 23 Lua files parse as 5.1 and 24 TOC files exist.
New cases cover paged results, throttling, duplicate starts, source ownership,
stale callbacks, server failures, secret values, native UI early returns, account
persistence, faction/realm/variant separation, retention, capacity, chart gaps,
and confirmed deletion. Original art and prior functionality pass their checks.
Native API/UI semantics were checked against the Forever export (SOURCES.md).
Live Auction House requests, price matching and chart appearance still require
the user's manual client acceptance; no in-game scan was performed here.

## 0.6.0 Armory

`Data/Equipment.lua` reads QuestieDB item IDs in slices. The shortlist uses
item classes 2 and 4 and an inclusive required-level window. The client supplies
the final level, slot, player eligibility and stat tables. The job shares the
book's cancellation and combat pause logic. The request queue holds at most 48
outstanding item loads. The active character's results stay in memory only.

`Presentation/Equipment.lua` keeps the slot selector on the left page. The right
page measures a small pool of visible rows on demand. Each item appears once in
the all-slots list. Stat comparisons use each eligible slot separately and include
both hands for swaps that displace a two-handed item or replace both hands.

Run `node work/validate-compendium.cjs` to check Lua 5.1 parsing, assets, and
simulated behavior including `work/equipment-tests.lua`. A separate read-only
check of the installed QuestieDB 1.1.11 metadata examined 23,978 IDs per level.
The level 20 shortlist contained 634 records before applying client restrictions.
Live eligibility, tooltip content, layout and timing still need in-game checks.

## 0.7.0 chapter openings and faction filters

`work/build-initials.ps1` typesets the seven decorated initials into a 512 by
256 BGRA texture using GDI+ and the locally installed Old English Text MT.
`Book.lua` selects the 128-pixel cell matching the opening letter. Unrecognized
initials leave the complete heading intact. No font file is bundled.

`Data/Factions.lua` uses the provider's wide race masks and checks giver
affiliation when a quest has no mask. Equipment uses an explicit tooltip
restriction first, then recorded drops, reward quests and vendors. Gear is
classified once per scan. The picker filters cached results. Quest searches
and plans filter before the result limits and retain progress criteria.

Run `node work/validate-compendium.cjs` for simulated UI and data checks.
`node work/verify-area-data.cjs` checks the separately installed QuestieDB
metadata for RFC, earlier steps and representative gear sources.

## 0.9.0 Atlas dungeon loot

`Data/DungeonLoot.lua` builds a session index in timer batches on first use.
The quest planner and loot index share destination rules. An item has a single
entry per dungeon and references every matching creature, object and quest.
The quality queue reads only the selected dungeon, allows up to 40 outstanding
loads and handles ITEM_DATA_LOAD_RESULT. Navigation cancels pending work.
Disabling Atlas or the reference module clears the index.

`node work/validate-compendium.cjs` exercises item quality, load failures,
combat, navigation, large catalogs, mixed sources and the rendered book.
`node work/verify-area-data.cjs` also checks all 28 dungeon groups against the
installed reference before quality filtering. It cannot verify live rarity.
To verify the bundled supplement, run
`node work/build-reported-drops.cjs --check --fetch` or replace `--fetch` with
the path to the pinned JSON file. The script checks the source digest before
parsing the data. Omit `--check` to rebuild the Lua table and its notices.
