# Rooms sized by their level design (round 10)

Date: 2026-12-03. Rules: docs/reference/RULES.md 6, 19, 22 to 30. Plan drawn by
`python tools/plan/rooms_level_design.py` into `2026-12-03-rooms-level-design.png`
(top views, x right, z down, 8-stud grid). Built by
`tools/studio/rooms_by_level_design.luau` (replayable); the crates by
`tools/studio/quais_crate_props.luau`. Every number below was measured in the
Studio place by raycasts after the build.

Each room keeps its front wall plane, doorway (14 x 16), threshold and lintel;
only the side walls, back wall, floor and ceiling moved. The free space around
each new volume was checked first (parts of the place, visible or not): none
collides with another room, the tower's corridor or the enclosure.

## What happens in each room, and the size it needs

| Room | What the player does | Inside (x by z), high | Was |
|---|---|---|---|
| E04 The Crates | runs over crates spread over the floor; after 1 and 2 rebirths 3x and 9x more crates come (Caisses.crowd, capped at the 80 slots) | 81.8 x 68.0, 22 | 44.8 x 42.0, 18 |
| E07 Titles | stands in the roll circle, reads the index on the back wall, buys upgrades on the right wall, reads the guide by the entry | 68.0 x 58.8, 22 | 38.0 x 40.8, 22 |
| E06 Boss | fights in an arena: dodges 40-long bars and 10-radius circles, steps out of sword reach on every side | 89.3 x 88.0, 40 | 40.8 x 40.0, 22 |

- Crates: the crate area is 63.5 x 49.5 (centres), 10 x 8 = 80 slots, a crate
  every 7 studs (CRATE_GAP 4, was 0.5): the same capacity, so the simulator
  is unchanged, with room to run between crates. 7.6 to 7.8 studs of bare
  floor along every wall (the test keeps it between 3.5 and 8). The boat and
  the winch stand in the back corners, outside it. Twelve lamps.
- Titles (references 38 to 42): roll circle (radius 8) in the room's middle;
  the titles index 30 x 16.875 (16:9) flat on the back wall; the upgrades
  16 x 10.4 (800:520) flat on the right wall; the guide on the left wall by
  the entry; the room panel on the left wall; a floor spot for the Robux
  stand by the right wall. The east wall stays: the tower's corridor (x 4970.4)
  is 3 studs past it, so the room grew west and back.
- Boss: the boss stands at the far side (19 studs from the back wall, in line
  with the doorway), the duel circle in the arena's middle; attacks are drawn
  around the arena's middle (QuaisWorld.arenaCenter). No room panel (rule 22).
  The rebirth room moved 48.5 studs back with the back wall.

## Guides (rule 23)

A standing board on two dark posts, 10 x 5.625 (16:9), its middle 5.3 over
the floor, 1.5 studs off a side wall, 2 to 12 studs inside the front wall,
facing across the room. The registre's side walls are full (fresco, barrels,
ship, crates): its guide (9 x 5.06) hangs on the inside of its front wall,
left of the doorway, over the mooring post.

## Crate props

`ReplicatedStorage.QuaisProps.QuaisCrate` and `QuaisCrateGolden`: 3 x 3 x 3
(3.06 with the ropes), 28 parts, PrimaryPart `Body`: plank body, 12 edge
battens, seams, 8 indigo corner brackets, two rope bands over the lid, a
turquoise tag (the golden one: foil planks, brass brackets).
