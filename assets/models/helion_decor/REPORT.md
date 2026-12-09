# Helion Sands (zone 2): wall and tower decor props, report

The 15 props are built, checked and exported. **Nothing was uploaded, nothing was committed, and Studio was not touched.**

## What is here

| Prop | Pivot | Tris / budget | Size in studs (Roblox X, Y, Z) | px/stud |
|---|---|---|---|---|
| Column_Papyrus | floor | 856 / 1500 | 2.54 × 12 × 2.54 | 29.4 |
| Column_Papyrus_Short | floor | 856 / 1500 | 2.54 × 8 × 2.54 | 29.1 |
| Banner_SunDisk | wall | 902 / 1500 | 4.12 × 6.71 × 0.52 | 43.0 |
| WallLantern_Brass | wall | 616 / 1500 | 1.32 × 2.55 × 1.42 | 47.3 |
| HangingLantern_Brass | ceiling | 826 / 1500 | 1.41 × 3.96 × 1.22 | 46.9 |
| Jar_Clay_A | floor | 708 / 800 | 1.34 × 1.87 × 1.14 | 50.0 |
| Jar_Clay_B | floor | 412 / 800 | 1.00 × 1.50 × 0.98 | 49.1 |
| Jar_Clay_C | floor | 376 / 800 | 1.21 × 1.19 × 1.19 | 49.3 |
| CatStatue | floor | 916 / 1500 | 1.50 × 2.88 × 1.30 | 47.8 |
| ScarabRelief | wall | 650 / 1500 | 3.00 × 3.00 × 0.49 | 43.0 |
| WingedSunDisk | wall | 538 / 1500 | 8.16 × 2.05 × 0.50 | 38.2 |
| WallNiche | wall | 408 / 1500 | 3.32 × 4.00 × 1.52 | 27.7 |
| SandDrift | floor | 178 / 300 | 2.60 × 0.65 × 1.10 | 32.4 |
| SandTrickle | wall | 226 / 300 | 1.24 × 3.09 × 0.77 | 44.1 |
| Cactus_Small | floor | 255 / 300 | 1.24 × 1.08 × 0.94 | 47.3 |

Layout:
- `<Name>/`: the model as `.fbx`, `.obj` + `.mtl` and `.glb`, and `build_report.json`.
- `atlas/`: ONE 1024 atlas shared by all 15 props, so a single upload. `HelionDecor_atlas_studio.png` is the graded map every export points at. The raw atlas and the grade-class map sit next to it.
- `renders/`:
  - `<Name>.png` for each prop;
  - `_lineup.png`: every prop to scale, with a 5-stud figure;
  - `_context_wall.png`, `_context_close.png`, `_context_door.png`.
- `manifest.json`: sizes, pivots, sockets, notes and re-import results.
- `_qa/`: UV overlays and the re-import check.
- `_src/`: the build scripts.

## How they were made
- **Geometry:** bmesh in headless Blender 5.2, with the pipeline copied from `quais_decor/_src`. 1 unit = 1 stud; the front faces Roblox -Z.
- **Texture:** one shared atlas, painted in three layers:
  1. the base pattern;
  2. an AO and edge bake;
  3. our own motifs: the lapis and gold triangle frieze, the 8-ray sun, the winged sun disk, the scarab, papyrus and the cat's face.

  The palette is that of `docs/design/zone2-helion-sands.md` §2.
- **Critic pass:** a fresh-eyes critic reviewed the renders, and these items from its list were fixed:
  - richer gold and darker bronze lanterns;
  - wider lanterns with a lapis ring in geometry;
  - a new sand trickle and a better cat anatomy;
  - the column capital flares;
  - deeper wings on the sun disk, and a level scarab;
  - a shallower niche with a keystone;
  - 18-sided jars, a bigger banner emblem, a kidney-shaped drift and quieter cactus spines.

## Checks
- Every prop is under budget.
- FBX, OBJ and GLB re-import with the same tris and sizes, the right pivots, the studio atlas bound, and 0 overlapping UV faces.
- The atlas has 0 overlapping pixels, all UVs are in 0 to 1, and the set covers 42 % of the atlas.
- The renders were compared with `ui/concepts/zone2/` by the builder, and with the context render by Game design.

## Placing them in Studio
- Set `MeshPart.Size` from the manifest.
- Use the one studio atlas as `TextureID` for all 15, with SmoothPlastic and Color white. The manifest's `texture_id` is `REPLACE_ME` until the owner approves the upload.
- Lights: an Attachment `LightPoint` with a warm PointLight (255, 190, 110; Range 12 to 16; Brightness about 1):
  - WallLantern_Brass: (0, -0.25, -0.85) from the origin;
  - HangingLantern_Brass: (0, -2.815, 0) from the origin.
- WallNiche has a `niche_floor` socket at (0, -1.65, -0.85) from the origin. Put the cat's or a jar's floor pivot there.
- Collision:
  - off for the banner, the reliefs, the lanterns, the trickle and the scatter;
  - invisible blockers for the columns and the niche.
- SandDrift's high back edge goes flush against the wall. SandTrickle's bbox bottom is the heap base.

## Rebuild
1. `powershell -File _src/run.ps1` (about 60 s).
2. The same with `-Script lineup_render.py`, `context_render.py` and `qa_reimport.py`.
3. `python -I _src/qa_uv.py` and `python -I _src/make_manifest.py`.

## Concerns
- The grade factors are the zone 1 ones, not measured for zone 2: compare them in a real Play session before uploading.
- How Roblox reads FBX units was not tested.
- The meshes are open (hidden faces removed): use collision off or simple blockers.
- Texel density runs from 28 to 50 px/stud. The niche and the columns are the softest.
- Critic items still open:
  - the niche stands 1.2 proud, plus its sill, to hold the cat's plinth;
  - no dark bronze cat variant;
  - the scarab keeps three leg pairs;
  - the jar bands show texel steps very close up;
  - the banner is 4.1 wide with its finials (the brief said 3.0);
  - the cactus was not scaled up;
  - the drift is 0.65 high (the critic asked for 0.9);
  - the trickle is a little rod-like up close;
  - the teal feathers of the sun disk are subtle.
