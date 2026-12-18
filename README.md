# Ancient Tome for WoW Forever

An illustrated grimoire you can open and browse in game, with linked reference
pages, personal notes, and a shared account ledger.

Version **0.9.0** targets WoW Forever, interface **16001**.

## Features

- Weathered book artwork, illuminated chapter initials, a cover, tabs, and bookmarks.
- Separate faction menus for usable equipment and quest lists, saved per character.
- Floating book icon with size, position, visibility, and drag-lock options.
- Compendium chapters for quests, creatures, items, areas, professions, and more.
- Armory equipment search with slot filters, item stats, and gains and losses
  compared with the gear your character is wearing.
- Item tooltips with quest uses, crafting uses, vendor value and the latest
  Auction Ledger price with its age.
- Two scrollable account-wide notes pages for material requests and alt plans.
- Area quest planning with pickup locations, levels, prerequisite chains, and
  the current character's progress. Search a dungeon or zone, such as RFC.
- Atlas loot pages with Rare or better drops and quest rewards for 28 dungeon
  groups. Search by item, boss, chest or quest, then follow the source links.
- Auction House favorites scans with saved prices, availability, dated history,
  and charts under the **Coin** tab. No Auctionator dependency for this feature.

## Installation

1. Download this repository with **Code → Download ZIP**, or clone it.
2. Copy the **AncientTome** folder inside [`outputs`](outputs) into your game's
   `_forever_/Interface/AddOns/` folder.
3. Confirm the resulting path is
   `_forever_/Interface/AddOns/AncientTome/AncientTome.toc`.
4. Enable Ancient Tome at character selection. Use `/reload` when updating an
   already enabled installation.

For dungeon loot, Armory equipment searches, destination quest lists and the full static reference, install the official
[QuestieDB Forever 1.1.11 release](https://github.com/Questie/QuestieDB/releases/tag/v1.1.11)
separately and enable it. Restart the client after adding a new dependency.
Shared notes and the original field guide work without QuestieDB. TomTom and
Auctionator integrations are optional.

## Getting started

Left-click the floating book to open it; right-click for options.

| Command | Opens |
| --- | --- |
| `/tome` | Book cover |
| `/tome options` | Icon and tooltip settings |
| `/tome account` | Shared notes, also available from the **Shared** tab |
| `/tome area RFC` | Ragefire Chasm destination search |
| `/tome loot` or `/tome loot RFC` | Atlas dungeon directory or a matching dungeon list |
| `/tome gear` | Usable equipment and stat comparisons |
| `/tome auctions` | Auction House favorites and price history |
| `/tome search <name>` | Compendium name index |
| `/tome notes` | Original character-specific notes |
| `/tome icon reset` | Restores a hidden or misplaced icon |

Shared notes save as you type; WoW writes them to disk on normal logout or
`/reload`. They are shared by characters on the same WoW account and installation.
Quest progress and faction filters are specific to each character.

Click **Both factions** in **Check Usable Equipment**, **Quests**, or an area
quest plan. Choose **Horde only** or **Alliance only** for exclusive listings.
Choose **Horde + shared** or **Alliance + shared** to include common quests
and drops. **Both factions** also includes entries with unknown affiliation.
Gear labels identify a tooltip restriction or the sources recorded by QuestieDB.
A faction vendor or quest reward does not necessarily restrict who can wear it.
Area plans follow the quest filter. Class, race and other requirements still apply.

Choose **Atlas → Dungeon loot**, select a dungeon, and use **All**, **Drops**
or **Rewards**. Search by name, item ID or source. For example, choose
**The Deadmines** and search for **VanCleef**. Hover for an item tooltip.
Click an item for its sources, then use **Back** to return to the list.
The list covers both factions and all classes. An asterisk marks a
[player-reported drop](outputs/AncientTome/REPORTED-DROPS-LICENSE.txt).

The client checks quality as you browse. The first lookup builds the source
index and can take a few seconds. If item data is missing, click the retry
line. Coverage depends on recorded dungeon locations, sources and player
reports. Missing or outdated records can leave gaps.

Choose **Armory → Check Usable Equipment**. A level 20 character sees gear
requiring levels 18 through 22. **Now** shows what you can wear today, **Soon**
shows the next two levels, and **Unverified** holds items with unclear requirements.
Pick a slot or search by name or item ID. Green numbers show gains and red numbers
show losses. Hover for the item tooltip or click for a detailed comparison and
a link to sources. Results depend on the installed QuestieDB catalog and the
numeric stats Forever provides. Set bonuses and special effects can change the outcome.

For prices, star items in the native Auction House, open **Coin → Favorites &
price history**, and click **Scan favorites** while the Auction House is open.
Each completed scan records the price displayed in the favorites list. Click an
item for its dated observations, low/high/average and 7/30/90/180-day chart.
You can read saved prices away from the Auction House. When Forever hides the
realm name, characters in the same region, ruleset, and faction share a history.
If the region or ruleset is unavailable too, the ledger saves those scans under
**This character only**. Earlier histories remain available under **Market**.
Each item variant keeps up to 240 observations from the last 180 days.

Hover a tracked item to see the **Auction Ledger** price and how long ago it
was recorded. The tooltip uses your character's current market, even when
you're browsing a different market in the book. If the latest scan found no
listings, the tooltip says so. You can turn this line off under **Options →
Item Annotations → Auction Ledger price and age**.

See [installation and command details](outputs/AncientTome/INSTALL.txt),
[development notes](outputs/AncientTome/docs/DEVELOPMENT.md), and
[manual client checks](outputs/AncientTome/docs/CLIENT-ACCEPTANCE.md).
The automated checks simulate character and item data, book controls, and
Auction House events. Live dungeon loot, Armory and Auction House checks are pending.

## Source and licensing

The installable addon is in [`outputs/AncientTome`](outputs/AncientTome).
Development and verification scripts are in [`work`](work).

See the [original code and artwork license](outputs/AncientTome/LICENSE.txt),
[third-party notices](outputs/AncientTome/THIRD_PARTY.txt), and
[source inventory](outputs/AncientTome/docs/SOURCES.md).
QuestieDB and other optional addons are not bundled. This is an unofficial
World of Warcraft addon.
