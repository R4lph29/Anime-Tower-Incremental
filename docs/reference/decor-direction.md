# Decor direction, zone 1 "Les Quais" (template for every zone)

User request, 2026-12-03: the rooms look empty and "Garry's mod" (a few flat plates). They should be harmonious, with a real art direction, like the reference game.

What makes the reference look good:
- one pattern per surface, repeated on a grid like blocks, so the joints line up;
- decor on the walls: banners, and mushrooms stuck to the walls more or less at random;
- pillars;
- ceilings that are not bare.

Also keep in mind:
- The tower's blue inner walls are liked. Their only problems are flicker and visible seams: the pattern changes from one panel to the next.
- We take the reference's IDEAS, never its art, names or textures.

Skills used to write this:
- `fwjelaa:fwjelaa-worldbuilding`: work macro to micro, compose story groups, cluster scattered detail at edges and seams, budget, then audit.
- References looked at: `jungle-sim` 17, 18, 27, 30, `stairs` 01-05, and the tower tour `jungle-sim` 43-102 (posted 2026-12-03).
- Closest zone to our theme: the lake zone, `jungle-sim` 63-70 (coral, seaweed, shells, boat, water walls). The tower shaft the user likes: 69.

## 1. The rule that makes it look designed
Every surface type gets ONE tiled pattern, set as a world-aligned material, so neighbouring parts continue the pattern with no seam. The joints of the blocks (grout, plank seams) are part of the texture: stacked parts read as built blocks, not as plates.

- Use **MaterialVariants** in MaterialService. A Part's material tiles in world space, so two touching parts continue the same pattern.
- Do **not** use per-part `Texture` instances on large walls: each one restarts its pattern, and that is the seam the user sees.
- If a `Texture` has to stay, set `OffsetStudsU/V` from the part's world position (mod `StudsPerTile`). Use the SAME asset on all four sides of a shaft.
- Trims and level changes:
  - a turquoise line at each floor and each edge, as on the stairs;
  - a limestone block base course along the bottom of every wall (soubassement), 4 studs high;
  - a frieze at the top.

## 2. Palette (rule 31 and the stairs)
| Role | Colour |
|---|---|
| Dominant | indigo #3D3880 / navy |
| Accent | turquoise #2ED6C8 (neon #39FFE8 only on trims) |
| Stone neutral | limestone #D8C9A3 |
| Warm neutral | sand |
| Wood | graded brown, as the pier props (rule 49) |
| Warm light | #FFCF82, low |

Saturation goes on interactables and rewards (the crates, the pick-up zone), never on big walls.

## 3. Surface kit (MaterialVariants, named `<Base><Surface><Variant>`)
| Name | Base | Use | Pattern |
|---|---|---|---|
| `LimestoneBlockQuai` | Limestone | wall base course, pilasters, door frames | 4 x 2 stud blocks, offset rows, darker grout |
| `SlateCellQuaiBlue` | Slate | tower inner walls, room upper walls | the blue cracked-cell stone the user likes (from the tower's current texture), one asset everywhere |
| `WoodPlanksQuaiDeck` | WoodPlanks | ceilings, pier floor | 1-stud planks, dark seams, graded brown |
| `PavementQuaiSand` | Pavement | room floors outside the play zone | sand pavers, 4 x 4 studs |
| `SlateTileQuaiIndigo` | Slate | ceiling coffers, banners' backs, step sides | indigo tiles 2 x 2 studs |

Textures are tileable 1024 px images: colour, plus normal where possible. They are made by the texture agent (Codex image generation or Blender bake) and uploaded only after the user's OK (rule 48).

First Studio check (2026-12-03, `checks/quais_textures_studio_*.jpg`): the four variants exist in MaterialService and tile on the right grid. Measured on a wall in the crates room, against a white SmoothPlastic panel (it reads 210, 195, 184), the colours come out darker and about twice as saturated as their maps:

| Variant | Map mean | Studio mean | Luminance | Saturation |
|---|---|---|---|---|
| LimestoneBlockQuai | 150, 142, 123 | 142, 115, 75 | x0.83 | 0.11 to 0.31 |
| WoodPlanksQuaiDeck | 112, 88, 65 | 55, 30, 17 | x0.39 | 0.27 to 0.53 |
| PavementQuaiSand | 143, 131, 108 | 113, 85, 50 | x0.68 | 0.14 to 0.38 |
| SlateTileQuaiIndigo | 49, 47, 89 | 23, 16, 52 | x0.43 | 0.31 to 0.53 |

The darker the map, the more it loses. Targets in Studio: the wood like the pier posts (about 80, 46, 25); the indigo like the palette (#3D3880, it is near-black now); the limestone lighter and less yellow (#D8C9A3). The fix goes in the colour maps (rule 49), then a new upload with the user's OK.

## 4. Rooms: what every room gets
Ceiling: never a bare plate.
- Planked ceiling (`WoodPlanksQuaiDeck`) with a grid of wooden beams every 8 to 12 studs; iron brackets where a beam meets a wall.
- 2 to 4 hanging lanterns on chains over the play zone (warm, low; rule 41 stays: the light stays even).
- A fishing net with floats draped between two beams, in one corner.

Walls, bottom to top:
1. Limestone block base course, 4 studs (two whole rows of 2-stud blocks).
2. Upper wall in `SlateCellQuaiBlue` (or planks in a wooden room).
3. Turquoise frieze line.
4. Pilasters (limestone, with a base and a cap) every 12 to 16 studs, and at every corner.

Wall decor, between the pilasters, one story group per bay:
- a banner (indigo, with a turquoise anchor emblem);
- a wall lantern;
- a net with floats, a ship's wheel, or crossed oars.

Scattered "life", the role the mushrooms play in the reference:
- barnacle and shell clusters plus seaweed tufts, stuck on the walls;
- in clumps, denser near corners, the base course and the seams; seeded random rotation and scale.

Keep clear:
- the doorway, the guide and panel gantry, the pick-up zone;
- every interactable: nothing in front of it, nothing that collides (decor: CanCollide, CanTouch and CanQuery off).

## 5. Tower shaft
- **Fix the flicker.** Run `tools/studio/zfight_scan.luau` on the shaft walls. No two faces at the same place (rule 40).
- **Fix the seams.** One wall asset on all four sides, world-aligned (section 1). The pattern must run across every panel joint and every floor.
- **Pillars.** A stone pillar at every shaft corner; a turquoise ring at each landing.
- **Wall life.** Barnacle and shell clusters and seaweed, semi-random, in clumps. Banners at the landings, one per side per turn.
- Keep the climb clear. Decor never touches a step's box: the fall rule reads the steps' boxes.

## 5b. Room shapes (rule 54)
Not every room is a box. Approved by the user (2026-12-03): each zone 1 room gets a shape from a real place on the quays:
- crates room: a dock warehouse, half-cylinder roof (hangar), beams across the curve;
- chest room (Smugglers' Den): a smugglers' cellar, low vaulted brick, octagonal centre;
- titles room: a lighthouse room, round or octagonal, the roll circle in the middle;
- skill tree: an open pier over water, posts and ropes around the plates;
- boss room: a ship's deck or a round harbour basin.
The shape must keep the tower's doors and landings in line (rule 33) and the gameplay zone readable (rule 35).
A square room is fine when its timber frame rounds it: posts along the walls, diagonal or curved braces from each post up to the ceiling beams, arched supports in the corners, like a real wooden house (references 43-47, 97). Prefer this cheap way when a full reshape costs too much.

## 6. New props (Blender, the same pipeline as `assets/models/quais_props`)
Rule 55: many different props per room, all on theme, simpler than the first crates (fewer pieces, flat colour areas, chunky bevels) but just as clean. Lake-zone ideas to adapt, never copy: coral clumps, seaweed, shells, a small boat, jellyfish lamps.
| Prop | Size (studs, about) | Notes |
|---|---|---|
| `Banner_Wall` | 3 x 7 | indigo cloth, turquoise anchor, wood rod |
| `WallLantern` | 1.5 x 2.5 | iron sconce, warm glass; attachment for a light |
| `HangingLantern` | 1.5 x 4 | chain plus lantern; attachment for a light |
| `CeilingBeam` | 8 x 1.2 x 1.2 | wood beam, iron straps; tiles end to end |
| `BeamBracket` | 1.5 x 1.5 | iron corner bracket |
| `FishingNet_Wall` | 6 x 4 | net with cork floats |
| `ShipWheel_Wall` | 3 x 3 | wood and brass |
| `OarsCrossed` | 4 x 4 | two oars |
| `BarnacleCluster` | 1 to 2 | three shapes in one file |
| `SeaweedTuft` | 1 x 2 | hanging |

Stylized, chunky and clean, like the pier props. Same atlas style, graded for the place (rule 49).

## 7. Order
1. In parallel, all local except the tower:
   - textures;
   - Blender props;
   - tower seams and flicker. This uses existing assets only, so no upload.
2. User OK, then upload the textures and props.
3. Dress the crates room as the template; capture and compare.
4. Dress the other rooms and the tower.
5. Save only with the user's OK.
