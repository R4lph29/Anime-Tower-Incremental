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

## Room height (user, 2026-12-03)
33. Rooms must be taller, not only wider: the current ceilings feel very low. Measure the free height above each room's floor before changing it, and stop at the next floor's structure (report the largest height that stays clear, the tower's landings and doors must still line up).

## Chest rooms: fixed price per hit (user, 2026-12-03)
34. In a chest room (Smugglers' Den and later chest rooms) the money of a hit is a FIXED number set by the room (for example 100 per hit), never a fraction of the Registre payout or of the money per second. It must not climb as the player earns more. Things that raise what a hit gives are only what the player buys or finds (tree plates, found items' bonuses, rebirth x10). The only reason a price or a payout is higher is that the room is higher in the tower: the second chest room (a later floor) has its own, bigger fixed number. Same for any fixed price in a zone: it is data in the room's config, not a formula of the player's income.

## Readable rooms, props, light (user, 2026-12-03, about the crates room)
35. A big room is not enough: it must be READABLE at a glance. The game area is delimited (a marked pier/zone with a border, a different floor, posts or rope), and the crates only spawn inside it, where the player wants to pick them up. The player must not run around the whole room.
36. Group what the player reads in one place, near the entry, facing him: the GUIDE sign and the upgrades panel side by side (not the guide at the far right and the panel on the left).
37. Props are placed with intent (a stack of crates by the pier edge, a crane by the water, rope coils by the posts), never scattered at random. If a prop does not help the room read, remove it.
38. Props and crates must look good: model them in Blender through the asset skills (game-asset-modeling, reference-modeling, uv-guided-texturing, use-3d-software, environment-artist; and roblox-3d-model for the Roblox export), or ask ForgeGUI when its credits are back. Never plain boxes. Uploading a model needs the user's OK.
39. Every upgrade button has its own icon (Crate Value, Spawn...): generate it with Codex, never reuse an unfit kit sprite. Uploading needs the user's OK.
40. No flicker: no two faces at the same place (z-fighting). Every decal/trim sits at least 0.05 stud off the surface it covers; check every room for coplanar faces after building.
41. Light is even and soft: no wall flooded with light while the rest is dark. Lamps on both sides with the same range and brightness, warm, low; check the room in Play from the entry before saying it is done.

## How to work on this game (process, user, 2026-12-03)
45. For every Roblox task, first load the skills that fit (roblox-map for any room, map or stairs; roblox-ui + stud-ui-clean-roblox for any screen; rk-plan, rk-kit, rk-blockout, rk-lumiere for rooms; game-asset-modeling, reference-modeling, uv-guided-texturing, use-3d-software, environment-artist and roblox-3d-model for any Blender prop or crate; codex-image:generate for icons). Say which skills were loaded and what each made you do, in the report.
46. Split big work between agents by role (Sonnet for screens, Opus for rooms/economy/Blender), each brief names the rules to read first. Verify each report yourself (gates, captures, rendered images) before telling the user it is done.
47. Look at every reference image before building (docs/reference/), and compare the Play result with it. Never say a thing is done without seeing it in Studio or the render; if the 3D view is black, say so instead of claiming success.
48. Assets (uploads, icons, models) go to Roblox only after the user's OK in chat.

## Imported props look like their Blender render (user, 2026-12-03)
49. An imported Blender prop must look in Studio like its Blender render, not only have the same shape.
    - The place grades every colour: Lighting.ColorCorrection adds saturation +0.2, contrast +0.08 and a warm tint, and Brightness is 2.5. A raw wood texture therefore comes out bright orange.
    - Compare a close Studio capture with the render. Fix the TEXTURE, not the place's lighting: pre-grade it with `assets/models/quais_props/_src/studio_grade.py`, upload it with the user's OK, then swap it in with `tools/studio/prop_textures_graded.luau`.
    - A MeshPart's Color does not tint its TextureID, so do not try to fix the colour that way.
    - Also look at each imported piece from above. Check it sits the right way round: each post on its own spot, and no rope hanging in the air.
