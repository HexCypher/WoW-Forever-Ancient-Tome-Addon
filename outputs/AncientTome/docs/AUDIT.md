# Grimoire audit — 9 December 2026

The 0.1.0 baseline contains four Lua files, one bindings file, two original TGA
textures, and twelve static pages. All six original chapters, the cover, animation,
bookmark, movement, scaling, sound and two writable pages are retained.

The source directory had no Git history. Commit `6388638` captures the baseline.
The existing installed folder is `World of Warcraft/_forever_/Interface/AddOns/AncientTome`.
Only AncientTome and BrotherhoodDirector were installed at audit time.
The installed `.build.info` reports **1.60.1.71309**, product `wowf`.
The target is interface **16001**, with Lua **5.1 syntax**. The live diagnostics
record `GetBuildInfo()` and `_VERSION`; syntax parsing is not a live runtime probe.

Risks found: numeric-only page addressing; a single hard-coded chapter list;
no data provenance or entity graph; no module isolation; no account storage;
no diagnostic log; no in-client validation record. The old browser preview is a
visual approximation and cannot validate WoW UI, textures, events or security.

Implementation sequence: compatibility and persistence; shared registry and
search; QuestieDB Quest Compendium proof; remaining chapter readers; parchment
presentation; offline regressions; installed-client acceptance. Each milestone
gets a local commit. Compatibility remains pending until observed in the client.
