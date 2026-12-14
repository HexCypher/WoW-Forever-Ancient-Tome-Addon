# Ancient Tome compendium architecture

1. **Presentation** — original Book.lua plus Knowledge.lua, one physical book with
   linked entries, indexes, marginal search, history and bookmarks. Legacy leaves
   remain available from the Compendium's Field Guide entry.
2. **Registry** — Core/Registry.lua owns chapter, provider, entity and module
   contracts. Keys are typed stable identifiers: `quest:123`, `npc:54`, `item:25`.
   AreaIDs and UiMapIDs are different types. Providers declare provenance.
3. **Data** — Data/QuestieDB.lua uses an installed, unmodified Forever QuestieDB
   through its documented API. Data/Live.lua collects only public game data.
   Optional integrations are feature-detected; no addon UI is embedded.
4. **Logic** — Core/Logic.lua searches providers incrementally, resolves graph
   links, paginates and manages history; Modules supply chapter-specific readers.
5. **Persistence** — Core/Persistence.lua migrates the original character DB in
   place and adds bounded discoveries, notes and goals. Account settings and
   diagnostics, the two shared notebook leaves, and observed auction history
   live in AncientTomeAccount.
   Static databases are never saved twice.

Compatibility access is centralized. Secret values are discarded before testing,
formatting, indexing or persisting. Combat pauses live collection and incremental
jobs. Calls, event handlers, jobs and module initialization are protected and
record failures without preventing unrelated modules from running.

Each module has an id, chapter descriptors and init callback. Disabling a module
removes its entries from search and navigation without deleting its saved data.
Queries use finite scheduled batches, cancel obsolete work, and do not install
a permanent OnUpdate or ticker. Entity detail cache is bounded; provider data
remains owned by the provider. Every displayed fact has a source category:
Reference (static), Live (current API), or Discovery (saved observation).

No gameplay actions, casts, targeting, purchases, automated quest acceptance,
movement, group invites or unsolicited addon messages are performed. Waypoints
are created only from an explicit click. No remote telemetry is sent.

Data/AuctionHistory.lua owns the manually started favorites query and its own
event/timer lifecycle, separate from cancellable compendium searches. Secure
post-hooks detect competing native queries without replacing their functions.
History commits only after the complete response. Account histories use realm
and faction when a realm is named, otherwise region, ruleset and faction.
If neither identity is available, AncientTomeDB.privateAuctionMarkets keeps
the character's scans separate. Presentation/AuctionLedger.lua supplies book rows and
reused chart primitives. The Coin module's shutdown cancels its active scan.
