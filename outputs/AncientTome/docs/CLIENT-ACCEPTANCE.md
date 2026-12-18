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
6. Select Both factions and cycle progress filters. Confirm they reflect this
   character. Availability may depend on additional restrictions.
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

## 0.5.0 manual check — pending

1. `/reload`, visit an auctioneer and star a material plus an equipment item.
   Include a favorite with no listings if possible.
2. Coin -> Favorites & price history -> Scan favorites (or `/tome auctions`).
   Wait for the saved count; compare prices and quantities with the native list.
   The chart's metric is that list's minimum, not confirmed sales or cached prices.
3. Click an item. Check its timestamp, price/availability and chart. Scan again
   later; both observations should remain, even within the same hour.
4. Try 7/30/90/180-day ranges and recorded-name/ID search. No-listing observations
   must leave chart gaps rather than zero-price points.
5. Close the Auction House and read the saved ledger. `/reload` and switch to
   another character on this account; history should remain. Other realms or
   factions should appear as separate markets.
6. Start a scan then cancel, close the AH, alter favorites or start another native
   search. Existing history must remain unchanged if the scan did not complete.
7. Check behavior when throttled, unavailable or interrupted by combat. An
   interrupted scan should require a new click, not resume an unsolicited query.
8. Check the per-item Forget confirmation; history is removed only on the second
   click, and the native favorite remains starred.
9. Confirm notes, area plans, icon options and item tooltips remain functional.
   Inspect `/tome diagnostics` if an error appears.

Offline: 291 simulated assertions passed. Live scanning and UI validation remain
pending; tests do not establish real-client compatibility or auction freshness.

## 0.5.1 blank realm check

After `/reload`, reopen the Auction House, use `/tome auctions`, and click
**Scan favorites**. With blank realm names, confirm the ledger shows the region,
ruleset, and faction or **This character only**. Check a price against the
starred list and verify that its history survives a reload. Named markets should
still be selectable under **Market**. The blank-realm scan passed in simulation.
Live confirmation remains pending.

## 0.6.0 Armory check

Live confirmation is pending. With QuestieDB Forever enabled, reload the UI.

1. Choose **Armory → Check Usable Equipment** and verify the required-level
   window. Check a known class restriction and compare **Now** and **Soon**
   against a native tooltip. Inspect **Unverified** separately.
2. Choose a slot, try a partial name, and page through matches. Hover an item,
   click for its full comparison, follow the sources link, and use Back.
3. Compare each ring separately. Test an empty slot, a negative change on a
   stat absent from the candidate, and a two-handed swap with an off-hand item.
4. Change gear with the list open and verify the new differences. Check that
   **Check again** retries unavailable data. Confirm that closing the book stops
   a running scan and that a scan interrupted by combat resumes after combat.

## 0.7.0 chapter art and faction menus

Live confirmation is pending.

1. Open the ten Compendium chapters and the six Field Guide spreads. Look for
   one large initial on each left chapter heading, including Account Ledger.
   Check the title fits, the notes editor works, and normal pages have no tile.
2. Open Check Usable Equipment. Change Both factions to Horde only, Alliance
   only and each shared option. Verify slot counts update, item stats remain
   visible, and Clear filters restores Both factions.
3. Change faction on a quest name search and a destination plan. Check that
   progress filters survive. Compare Horde and Alliance results for RFC.
4. Reload the UI and verify the two settings independently. Try another
   character and confirm its own choices are retained.

## 0.8.0 Auction Ledger tooltips

Live confirmation is pending.

1. Scan favorites at the Auction House and note a minimum price in Coin.
   Close the Auction House and hover that item in a bag and through a chat link.
   Compare the price with the recorded amount and check the age.
2. Check an untracked item, a different variant and an item with no listings.
   Verify a missing price never appears as a zero or a vendor value.
3. Turn off Auction Ledger price and age under Item Annotations. Re-hover the
   item and confirm other enabled annotations remain. Reload and check the
   setting persists. Turn the option back on to restore the line.

## 0.9.0 Atlas dungeon loot

Live confirmation is pending. Enable QuestieDB Forever and Ancient Tome.

1. Open Atlas → Dungeon loot, pick The Deadmines and let the first scan finish.
   Search for VanCleef under Drops. Inspect Cruel Barb and follow its source.
   Back should restore the search. Check for blue or higher quality in the
   native tooltip and verify the Tunic of Westfall under Rewards.
2. Clear the search. Compare All, Drops and Rewards. Each item should appear
   once per list. Look for faction labels, reported drops marked with an
   asterisk, and links to all sources for a shared item.
3. Open `/tome loot RFC`, then try a Dire Maul wing from a dungeon entry and
   The Shaper's Terrace from its quest plan. Compare their items with known
   drops. Check that a different dungeon's sources never linger.
4. Navigate away during a scan, return, and verify that loading pauses during
   combat. Retry unresolved items. Disable the reference module to check the
   guidance, then re-enable it and repeat a lookup.
