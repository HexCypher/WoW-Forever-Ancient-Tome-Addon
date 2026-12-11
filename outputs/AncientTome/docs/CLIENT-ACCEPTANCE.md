# Client acceptance

Target: installed Forever 1.60.1.71309, interface 16001. Actual Lua runtime and
feature acceptance will be recorded below after live tests. Offline syntax and
simulated APIs alone do not establish compatibility.

## Pending checks

- Load with official QuestieDB Forever 1.1.11 and inspect runtime/errors.
- Cover, chapter navigation, page bounds, original notes and scaling.
- Quest search, prerequisite/giver/reward links and history/bookmarks.
- Equipment snapshot and comparison; public party roster.
- Personal place and client waypoint; profession observation and ingredients.
- Native journal coverage, encounter/achievement events, auction/TomTom bridges.
- Combat restrictions and return to normal browsing.

Optional addons and gameplay-triggered features remain unverified until exercised.

## 0.3.0 manual check — pending

User elected to test manually. No computer control was used for this update.
Installed build manifest observed 2026-12-09: 1.60.1.71346 / wowf.

1. /reload. Find the small floating book near the lower-right side of the screen.
2. Left-click opens the cover; right-click opens Tome Options.
3. Change size; drag the icon; lock it and confirm dragging stops. Adjust X/Y.
4. Hide it, use the Options link in the book or /tome options, and restore it.
5. /reload again and confirm size, position and lock persist; original notes remain.
6. Hover Boar Ribs or another crafting material, plus a quest item and a plain
   vendor item. Compare the displayed per-item sell value with the normal tooltip.
7. Re-hover, move between items, and click a chat item link: no duplicated lines.
8. Toggle quest, crafting, price and master annotation options, then re-hover.
9. /tome diagnostics for errors. Annotation extensions deliberately skip combat.

Offline: 165 assertions passed; tests do not establish live client compatibility.

## 0.4.0 manual check — pending

User elected to test manually; no live gameplay or computer control was used.

1. `/reload`, open the tome and choose Shared. Write a character's material list.
2. Enter enough lines to scroll each page; check cursor following, mouse wheel,
   Escape to release focus, and navigating away without losing text.
3. Log out normally and enter another character on this WoW account. Open Shared
   and confirm the same text; edit it, return to the first character and recheck.
4. `/tome notes` must retain the original character-specific handwritten leaves.
5. `/tome area Ragefire Chasm` or `/tome area RFC`, then select Ragefire Chasm.
   Check pickup locations, the six source-listed quests and Hidden Enemies
   earlier steps. Click quest links, inspect giver/objective/reward references,
   and test Back, Forward and leaf navigation.
6. Cycle progress filters. Confirm they reflect this character; all factions and
   classes are listed, not a guarantee that each quest is currently available.
7. Try another dungeon (including one with alternate area IDs) and an outdoor
   zone. Check a quest picked up outside its destination remains discoverable.
8. Close/reopen or change destinations during lookup. Resume browsing after
   combat. Shared notes must also work with QuestieDB disabled.
9. Confirm launcher, options, tooltip annotations and personal notes still work.
   Inspect `/tome diagnostics` if any error appears.

Offline: 212 simulated assertions passed. Installed baked-data check scanned
6106 quests, yielding six RFC quests plus two earlier chain steps. Client dynamic
corrections, UI behavior, actual saving across logins and client performance are
still awaiting these manual checks.
