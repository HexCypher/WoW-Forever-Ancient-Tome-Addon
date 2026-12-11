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
