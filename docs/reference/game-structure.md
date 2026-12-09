# How the reference game is built (analysis)

Source: the teleport menu and room screenshots in `jungle-sim/22..37`, plus what the user explained (2026-12-03).
We reuse the PROCESS (order of rooms, why each exists), never the names or art. "Fossils" there = "chests" in our game.

## The zone list (teleport menu, files 22-32)
Each zone is a band of depth (for us: a band of tower height) with about 6 rooms, always ending with a Boss. Each room tile shows "N% completed".

| # | Zone (depth) | Rooms in order |
|---|---|---|
| 1 | Earth layer (0-110 m) | Surface, Upgrades, Earth fossils, Worms (game loop), Upgrade tree, Titles, Boss |
| 2 | Stone layer (110-240 m) | Stone fossils, Mine cart (game loop), Deep fossils, Trading post, Special upgrades, Boss |
| 3 | Spider nest (240-360 m) | Web fossils, Nursery (game loop), Upgrade tree II, Nest fossils, Spider titles, Boss |
| 4 | Sunken lake (360-520 m) | Lake fossils, Fishing dock (game loop), Upgrade tree, Abyss fossils, Special upgrades II, Boss |
| 5 | Frozen depths (520-660 m) | Frozen fossils, Trading post II, Frozen sanctuary (game loop), Glacier fossils, Titles III, Boss |
| 6 | Fungal cave (660-820 m) | Mushroom farm (game loop), Spore fossils, Upgrade tree IV, Mycelium fossils, Special upgrades III, Boss |
| 7 | The Void (820-980 m) | Void fossils, Zero-gravity chamber (game loop), Upgrade tree V, Echo hall (game loop), Eclipse fossils, Titles IV, Boss |
| 8 | Underworld (980-1140 m) | Graveyard (game loop), Crypt fossils, Upgrade tree VI, Bone fossils, Special upgrades IV, Boss |
| 9 | Pirate bay (1140-1300 m) | Plunder bay (game loop), Wreck fossils, Smuggler's den (game loop), Skull fossils, Titles V, Boss |
| 10 | The Core (1300-1800 m) | 18 rooms, three bosses (last zone): several game loops, 4 fossil rooms, 2 upgrade trees, Special upgrades V, Titles VI, pickaxe enchant, core trade |

## The recipe (why each room is there)
- **Every zone**: 2 chest (fossil) rooms, 1 or 2 game-loop rooms unique to the zone's theme, 1 boss at the end.
- **Game loop room**: any room whose name is not one of the known kinds (Worms, Mine cart, Nursery, Fishing dock, Mushroom farm...). It is the zone's own mini-game and resource.
- **Chest rooms** come in pairs: one early in the zone, one later with rarer items. They feed luck / money multipliers and the index.
- **Upgrade tree**: in most zones (1, 3, 4, 6, 7, 8, 10). Zone-only help (see memory `skill-tree-rules`). Resets at rebirth unless a special upgrade keeps it.
- **Titles**: every second zone or so (1, 3, 5, 7, 9, 10). Roll for titles.
- **Special upgrades**: about every second zone, starting zone 2 (2, 4, 6, 8, 10); never in the zone they help: they act on EARLIER zones. Two families (files 33, 34):
  1. Automation: e.g. auto-buy the farm's upgrades, auto-collect a resource wherever you are. Each panel: icon, description, OWNED, an On/Off button.
  2. Permanence: "X is no longer reset at rebirth" for an earlier zone's tree nodes, farm upgrades or chests. Each panel: icon, description, OWNED, "Kept forever".
- **Trading post / merchant** (zones 2, 5, 10; files 35-37): a shop restocked every 5 minutes at random (sometimes nothing). Rows by rarity (Common, Uncommon, Epic, Legendary, Mythic, Divine): icon, name, "+N% per level", level n/max or MAX, price in game money, "Out of stock"; the rarest row also sells for Robux; a Restock button (Robux) skips the wait. Bonuses: more money, more of the zone's resource, more chest luck, title luck, faster action.
- Alternation between zones: tree and special upgrades / titles and trading post swap so no zone has everything; each zone has exactly one "meta" room besides its chests and game loop.

## What it means for our game
- Zone 1 (done): Ledger (upgrades), Smuggler's Chest (chest), Crates (game loop), Skill Tree, Titles, Boss. Zone 1 of the reference also has one chest room, so the match is close; the reference adds a second chest room that we do not have yet.
- Zone 2 plan by the recipe: chest room, a new game loop, a deeper chest room, a trading post, special upgrades (acting on zone 1: keep zone 1 tree / chest finds at rebirth, auto-break crates), boss. No tree, no titles in zone 2.
