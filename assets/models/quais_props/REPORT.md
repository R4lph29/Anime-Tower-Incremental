# Les Quais – Crate Pier props: report

All 9 props are built, checked and exported. **Nothing was uploaded, nothing was committed, and Studio was not touched.**

## What is here

| Prop | Tris / budget | Size in studs (Roblox X, Y, Z) | Texture |
|---|---|---|---|
| Crate_Wood | 698 / 800 | 3.12 × 3.10 × 3.12 | 1024 |
| Crate_Gold | 752 / 800 | 3.12 × 3.17 × 3.12 | 1024 |
| CrateStack | 1464 / 1500 | 6.77 × 6.20 × 5.97 | 1024 |
| Bollard | 832 / 1500 | 2.64 × 2.42 × 1.86 | 512 |
| RopeCoil | 872 / 1500 | 3.52 × 0.94 × 2.52 | 512 |
| Barrel | 784 / 1500 | 2.07 × 2.80 × 2.07 | 512 |
| PierBorderPost | 558 / 1500 | 8.24 × 3.90 × 1.38 | 512 |
| PierBorderPost_End | 386 / 1500 | 1.38 × 3.90 × 1.38 | 512 |
| LampPost | 662 / 1500 | 1.70 × 10.0 × 1.70 | 1024 |

Each `<Name>/` folder holds:
- the model as `.fbx`, `.obj` + `.mtl`, and `.glb`;
- the texture, `<Name>_tex.png`;
- `build_report.json`.

The other outputs:
- `renders/<Name>.png`: a sheet of four views (three-quarter, top, front, back).
- `renders/_context_gameplay.png` and `renders/_context_close.png`: the whole kit placed together, with a 5-stud figure for scale.
- `manifest.json`: for each prop its size, the pivot offset to the base, its notes and the re-import check results.
- `_qa/`: the UV overlays and `reimport.json`.
- `_src/`: the build scripts, which can be rerun with `blender -b --factory-startup -P _src/props.py -- <Name>`.

## How they were made

- **Geometry:** every prop is modelled in code in headless Blender 5.2 using bmesh. Edges are chamfered, panels inset, and the round parts are lathed, with ropes swept along a path. No prop is a plain box.
- **Units and axes:** 1 unit = 1 stud. The base sits on the ground, and the front faces Roblox −Z.
- **Texture:** one painted atlas per prop, procedural with no photo textures. Every texel is traced back to its 3D point and painted in three layers:
  1. flat colour, wood grain, rope strands or stone;
  2. edges from a Cycles bevel bake plus an AO bake, so convex turns get the light colour and folds the dark one;
  3. stamps on top (anchor, star, bolts, glints).
- **Palette:** indigo iron, turquoise trim, amber/gold, limestone and warm wood.

## Checks

- **Budgets:** all triangle counts are under budget.
- **Re-import:** every FBX, OBJ and GLB was re-imported into a clean scene. All three formats give the same triangle count and size, the texture is bound, and Blender's own UV-overlap test finds 0 overlapping faces.
- **UV range:** all UVs are inside 0–1.
- **Self-review:** I looked at every sheet and at the kit in context.
- **Critic pass:** a fresh-eyes critic reviewed the renders, and these items from its list were fixed:
  - **Crate_Gold:** richer gold, polished-gold corners, and a raised turquoise gem in the star so it reads as rare.
  - **Border-post rope collar:** it had pinched corners; the corners now have a real bend radius.
  - **CrateStack:** it looked like pickups; the stencils are gone and a rope now lashes the cargo.
  - **Crate_Wood anchor:** it was too small and low-contrast; it is now larger with a cream outline.
  - **LampPost:** it was too thin; the pole is now chunkier and the lantern wider.
  - **Iron:** it was flat; it is darker navy with brighter painted edges and a painted highlight streak.
  - **Barrel:** the hoops were thin and the bung looked glossy; the hoops are thicker and the bung is matte.
  - **Bollard:** the rope tail showed a hole where it starts; the tail now begins inside the ring.
  - **Ropes:** they had a seam jump; the strand twist now closes cleanly round each loop.

## Placing them in Studio (controller)

- **Size:** set `MeshPart.Size` from the manifest. How Roblox reads FBX units was not tested; the OBJ is in plain studs.
- **Texture:** use `TextureID` (or `SurfaceAppearance.ColorMap`), with Material SmoothPlastic and Color white.
- **PierBorderPost:** the rope runs +X to the next post, exactly 8 studs away. End each run with `PierBorderPost_End`, for example on both sides of the entrance gap. The mesh bbox is not centred on the post, so use `pivot_offset_to_base`.
- **LampPost:** the glass is painted, not emissive. Add a warm PointLight at `light_spot_roblox_from_centre`, which is (0, 3.53, 0) from the part centre. Place lamps on both sides of the zone (rule 41).
- **Crate_Gold:** a Sparkles emitter or a soft light would make it read as rare even more strongly. That is optional and the controller's call.

## Concerns

- **FBX units:** untested in Studio, as above.
- **Texel density** is not uniform across the kit. It runs from 31 px/stud (CrateStack: four crates on one 1024 map) to 119 px/stud (LampPost). The crates sit at the 1024 cap at 56–60 px/stud.
- **Open meshes:** the meshes are not watertight. Faces nobody sees, such as bottoms on the ground, are left out on purpose.
- **Rope gaps:** rope ends lie about 0.02 stud above the deck because the tubes are 6-sided.
- **Bollard crease:** a small dark crease remains where the rope tail leaves the neck ring. It is a contact shadow.
- **Indigo vs walls:** the critic worried the indigo iron could merge with indigo walls. I darkened the iron and brightened its edges, but this needs checking in Studio against the real room colours.
- **Texturing route:** the image-model painting step from the uv-guided-texturing skill was replaced with deterministic procedural painting. I chose base colour only, with painted edge accents that match the reference style.
