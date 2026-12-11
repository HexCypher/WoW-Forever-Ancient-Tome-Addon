# Ancient Tome for WoW Forever

An illustrated grimoire you can open and browse in game, with linked reference
pages, personal notes, and a shared account ledger.

Current version: **0.4.0**. Targets WoW Forever, interface **16001**.

## Features

- Weathered book artwork, a cover, chapter tabs, page navigation, and bookmarks.
- Floating book icon with size, position, visibility, and drag-lock options.
- Compendium chapters for quests, creatures, items, areas, professions, and more.
- Item-tooltip annotations for known quest uses, crafting uses, and vendor value.
- Two scrollable account-wide notes pages for material requests and alt plans.
- Area quest planning with pickup locations, levels, prerequisite chains, and
  the current character's progress. Search a dungeon or zone, such as RFC.

## Installation

1. Download this repository with **Code → Download ZIP**, or clone it.
2. Copy the **AncientTome** folder inside [`outputs`](outputs) into your game's
   `_forever_/Interface/AddOns/` folder.
3. Confirm the resulting path is
   `_forever_/Interface/AddOns/AncientTome/AncientTome.toc`.
4. Enable Ancient Tome at character selection. Use `/reload` when updating an
   already enabled installation.

For destination quest lists and the full static reference, install the official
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
| `/tome search <name>` | Compendium name index |
| `/tome notes` | Original character-specific notes |
| `/tome icon reset` | Restores a hidden or misplaced icon |

Shared notes save as you type; WoW writes them to disk on normal logout or
`/reload`. They are shared by characters on the same WoW account and installation.
Quest progress remains character-specific. Area plans include all factions and
classes and do not guarantee quest eligibility or exhaustive server coverage.

See [installation and command details](outputs/AncientTome/INSTALL.txt),
[development notes](outputs/AncientTome/docs/DEVELOPMENT.md), and
[manual client checks](outputs/AncientTome/docs/CLIENT-ACCEPTANCE.md).
The current build passed 212 simulated checks and an offline RFC check against
installed QuestieDB data; these do not replace in-game verification.

## Source and licensing

The installable addon is in [`outputs/AncientTome`](outputs/AncientTome).
Development and verification scripts are in [`work`](work).

See the [original code and artwork license](outputs/AncientTome/LICENSE.txt),
[third-party notices](outputs/AncientTome/THIRD_PARTY.txt), and
[source inventory](outputs/AncientTome/docs/SOURCES.md).
QuestieDB and other optional addons are not bundled. This is an unofficial
World of Warcraft addon.
