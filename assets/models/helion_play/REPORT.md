# Helion Sands (zone 2): gameplay props, report

The 5 props of the incubator room (landing 110) are built, checked and exported. **Nothing was uploaded, nothing was committed, and Studio was not touched.**

## What is here

| Prop | Tris / budget | Size in studs (Roblox X, Y, Z) | Origin |
|---|---|---|---|
| Incubator + Incubator_Glass | 2366 / 2500 (2110 + 256) | 5.00 × 8.01 × 5.04 | floor |
| Incubator_Cover | 1266 / 1400 | 5.50 × 6.83 × 5.55 | same origin as Incubator |
| FloorPlate_Red | 438 / 600 | 5.98 × 0.20 × 5.98 | floor; a flat slab, not a button (owner's rule) |
| SandTornado | 384 / 600 | 3.00 × 3.98 × 2.88 | on its spin axis |
| UpgradeBoard_Sun | 758 / 1500 | 16.11 × 6.90 × 0.94 | wall; 3 empty panels |

Layout:
- `<Name>/`: the model as `.fbx`, `.obj` + `.mtl` and `.glb`, and `build_report.json`.
- `atlas/HelionPlay_atlas_studio.png`: the one shared texture for Roblox. The raw atlas sits next to it.
- `manifest.json`, for each prop:
  - its size and pivot offset in Roblox axes;
  - its spots: TornadoSpot, RelicSpot, PriceTagSpot, PlateHint, StepZone;
  - the 3 board panel rectangles, for the SurfaceGuis;
  - collision suggestions, the glass transparency and the cover's shared origin;
  - an `unused` section for the dropped props.
- `renders/`: `lineup.png` (5-stud figure), `context_room110.png` (6 incubators, 2 covered, the plates and the board), and one sheet per prop.
- `_unused/`: the Sun Stele and its wall sun, dropped when the owner removed the room of landing 121 (2026-12-09). They hold their exports, renders, old manifest entries and the old atlas their UVs match. To bring them back, empty `DROPPED` in `_src/helion_props.py` and rebuild.

## How they were made
bmesh in headless Blender 5.2, with the pipeline copied from `quais_decor/_src`. One shared atlas, painted in three layers (base pattern, AO and edge bake, our own motifs). The palette is that of `docs/design/zone2-helion-sands.md` §2.

Critic pass, fixed:
- the tornado is one continuous funnel with spiral ridges, a ragged lip, a dust skirt and wind lines;
- the brass is a deeper orange-gold, and it covers the board's whole frame;
- the cover has 8 folds, a lapis hem stripe and a brass padlock at the rope knot;
- the cap has a cornice and a lapis dome with 8 ribs, with thicker posts on the diagonals;
- the glass keeps only 2 highlights;
- the plate has a darker rim, a new red fill and more atlas space;
- the board's wings are wider.

## Checks
- FBX, OBJ and GLB re-import with the same tris, size and pivot, with 0 UV overlap and 0 cross-mesh overlap.
- Spun, the tornado clears the glass by 0.07 studs.
- Game design looked at the lineup and the room context next to the concept `ui/concepts/zone2/03_room110_incubators.png`:
  - the plates are flat and walkable, as the owner asked;
  - the covered machines read as locked.

## Placing them in Studio
- Set `MeshPart.Size` from the manifest. Use the studio atlas as `TextureID`, with SmoothPlastic and Color white. The upload ids are `REPLACE_ME` until the owner approves.
- `Incubator_Glass` is a separate MeshPart: give it transparency, as set in the manifest.
- The tornado spins on its axis at TornadoSpot. A particle or Beam swirl in Studio helps it read better.
- The relic appears at RelicSpot. There is no relic mesh yet.
- The plate's trigger zone is StepZone (radius 3), as in `docs/design/zone2-rooms-99-110-spec.md`.

## Concerns
- The tornado is 3.98 tall, not 5, so that it fits in the glass. Up close it still reads a little like a cone.
- In warm light the brass stays close to the sandstone.
- Not done: rivet caps on the posts, and the exact base and plaque proportions.
- How Roblox reads FBX units was not tested.
- The sandstone grade is a guess, not measured in a zone 2 place.
