# Working rules (kept up to date)

Read this before any design, UI, room, economy or tree change. Every time the user corrects something or states a rule, add it here in the same turn (and in memory if it is durable). Update, never duplicate.

## Look and check
1. Before building or checking any UI, room or layout, open the user's reference screens in `docs/reference/` (see `README.md`, and `game-structure.md` for the recipe).
2. After each change, capture the result in Play and compare it with the matching reference. Say which reference matched and which did not.
3. When the user posts new screenshots of another game, copy them into `jungle-sim/` with the next number, add a row to `README.md`, and say what each one teaches. Our own game's screenshots are not references.

## Design
4. Reuse the process of the reference (order of rooms, why each exists), never its names, art, textures or exact layout.
5. A room exists only at a tower landing (steps 11, 22, 44, 55, 77, 88 for zone 1). There is no room at step 33. Game room numbers, never Studio names (E01..E06) with the user.
6. Size each room from its level design, generously: the crates room and the boss room at 40 x 40 were far too small (user, 2026-12-03). Only the chest room keeps its ruling (square 32, room about 50). Plan the room with the map skills first, then build.
7. Skill tree: walk-on plates, three branches, zone-only, small (about 10 to 13 plates), each plate costs ONE currency (money or jetons), currency alternates along a branch.
8. Special upgrades (later zones): permanent, not reset at rebirth; they automate tasks or keep earlier zones' things; they act on EARLIER zones, never their own.
9. Trading post / merchant: restocks every 5 minutes at random; rarity rows; Robux can skip the wait.
10. Zone 1 chest page: "Smuggler's Loot" left, "Bonuses" right, fixed, portrait, facing the camera. Finds show at the bottom right as a stacked list.

## Rebirth and zone gating (user, 2026-12-03)
15. Each zone ends with a boss, then a rebirth. A rebirth gives money x10 and crates (the zone's game-loop resource) x3. Same at the end of every zone: x10 again each time.
16. The next zone is gated by the rebirth: its stairs cost about x10 more than what the income without that rebirth can pay, so climbing without the rebirth is practically impossible. Zone N+1 requires the rebirth of zone N.
17. Prices inside a zone do NOT scale with rebirths: replaying a zone after its rebirth is a fast burst on purpose. The gate is the next zone's prices.
18b. A boss's hp is fixed by its zone and by the money per second a player of that zone makes. It never grows with the rebirth count: after a rebirth the same upgrade levels deal 10x more damage, so the boss falls much faster.
18. Numbers must go very high (up to about 1e100 and beyond): BigNum everywhere money flows, with readable suffixes at every size.

## Map and UI craft (user, 2026-12-03)
19. Rooms, stairs, pillars and maps: load the `roblox-map` skill and the `rk-*` skills first (the user's rule); do not build from memory. Do not hand-place decor when a skill covers it.
20. UI: `roblox-ui` + `stud-ui-clean-roblox` + ForgeGUI (credits out until 2026-12-11). The user judges the door and wall work well; stairs look ugly and the tower needs pillars (open task, after the mini-games).
21. Current focus: the mini-games (game loops, chests, titles, tree, boss). Map polish (stairs, pillars) comes after, unless the user says otherwise.

## Rooms: what goes in them (user, 2026-12-03)
22. No panel that says nothing: no room panel in the boss room, no generic room panel. A panel exists only if the player needs it (upgrades, index, guide).
23. Every room has a GUIDE sign: title + three numbered lines saying what to do (reference 42). The player must understand the game without asking.
24. A board on a wall is fixed flat on the wall (SurfaceGui). Camera-facing pages are only for things standing in the open (the chest pages).
25. Titles room = references 38-42: big index board on a wall (name, odds, times rolled, N/N found), roll HUD on screen while in the circle (3 reels, luck slider, auto toggle, price), upgrades panel on the right wall (luck, roll speed), guide sign. Title luck grows with the titles owned, so earlier titles help later zones.
26. Each room will have one permanent Robux purchase (later, not now).
27. No ceiling in the tower shaft.
28. Icons: never reuse an old icon that does not fit. Ask Codex for a new one (skill `codex-image:generate`), in the game's icon style. Uploading it to Roblox needs the user's OK.
29. Props must look good (the crates were ugly): build props and rooms through the map / model skills, not as plain boxes.
30. Zone 1 is the template: once it is right, zones 2, 3... are built the same way without asking the same questions again.

## Text
11. All in-game text is English. A game-loop room is any room with a name outside the known kinds.

## Process
12. Studio saves only with the user's OK, each time. Never Play or save while the user is testing.
13. Never delete a place part without checking it first; prefer moving to a parked folder.
14. Commits end with the Co-Authored-By trailer; never push, never touch `main`.

## Stairs look (user, 2026-12-03, sent 5-6 times and asked to keep it)
31. The stairs are the reference of docs/reference/stairs/ (01 to 05, from the user). They are a tall spiral tower: the steps are wide, read as a stair from above, have a bright cyan/teal edge on each tread, dark patterned sides and violet/purple accents, and the shaft is lit. Build the stairs and the tower in that look, not as plain grey boxes. Count the steps against the level design before building (not 143 for a flight of 44).

## Titles per roll (user, 2026-12-03)
32. A roll gives ONE title by default. Three titles per roll comes from a merchant upgrade bought in the shop (the "marchand" upgrade), not from the start. The HUD shows one reel until the upgrade is owned, then three. Never make three the base value.
