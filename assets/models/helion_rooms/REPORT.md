# Helion Sands (zone 2): room props, report

The 12 props are built, checked and exported. **Nothing was uploaded, nothing was committed, and Studio was not touched.**

## What is here

| Prop | Room | Tris / budget | Size in studs (Roblox X, Y, Z) | Attachment |
|---|---|---|---|---|
| Chest_Sand | 99 | 915 / 1000 | 3.16 × 2.17 × 2.28 | SparklePoint |
| Chest_Tomb | 154 | 1027 / 1200 | 3.72 × 3.10 × 2.56 | SparklePoint |
| Sarcophagus | 154 | 1004 / 1200 | 2.20 × 6.00 × 1.71 | — |
| Scaffold_Wood | 99 | 1509 / 1600 | 8.22 × 6.03 × 4.58 | BasketPoint |
| GoldPile_S | 154, 176 | 282 / 300 | 1.81 × 0.70 × 1.60 | — |
| GoldPile_M | 154, 176 | 578 / 600 | 2.44 × 0.92 × 2.08 | — |
| GoldPile_L | 154, 176 | 936 / 1000 | 3.92 × 1.39 × 3.39 | — |
| MarketStall | 132 | 1562 / 2000 | 6.00 × 5.40 × 3.56 | DisplayPoint |
| Astrolabe | 165 | 1406 / 1500 | 3.70 × 5.13 × 3.70 | SunPoint |
| GoldenDice_CardFan | 176 | 440 / 800 | 3.10 × 2.67 × 2.30 | — |
| Throne_Sun | 176 | 1090 / 2000 | 5.06 × 7.10 × 4.07 | SeatPoint |
| Torch_Brass | 121, 154 | 544 / 700 | 1.81 × 2.97 × 1.86 | FirePoint |

Layout:
- `<Name>/`: the model as `.fbx`, `.obj` + `.mtl` and `.glb`, and `build_report.json`. The pivot is the bottom centre, on the floor, and the front faces Roblox -Z.
- `atlas/`: ONE 1024 atlas shared by all 12 props.
  - `HelionRooms_atlas_studio.png` is the file for Roblox.
  - `HelionRooms_atlas.png` is the raw atlas, used by the renders.
  - `HelionRooms_gradeclass.png` is the grade map.
- `manifest.json`: sizes, pivot offsets, attachment positions in Roblox axes, collision suggestions, placement notes and QA numbers.
- `renders/`:
  - `_lineup.png` (5-stud figure);
  - `_context_vault.png`, `_context_palace.png`, `_context_chests.png`;
  - `<Name>.png`.

  The flames in the context renders are placeholder cones.
- `_qa/`: `reimport.json` and `uv.json`.
- `_src/`: `rooms_props.py` (the builders), and `helion_lib.py` (a copy of the quais_decor library with the Helion additions).

## How they were made
- **Geometry and texture:** bmesh in headless Blender 5.2, with the pipeline copied from `quais_decor/_src`. One shared atlas is painted in three layers (base pattern, AO and edge bake, our own motifs). The palette is that of `docs/design/zone2-helion-sands.md` §2.
- **Atlas:** coverage is about 47 %. Texel density is about 23 px/stud on most props, 27 on the chests, 37 on the dice, 42 on the coin heaps and 17 on the scaffold.
- **Critic pass:** one fresh-eyes critic pass, and its top items were fixed:
  - more saturated gold;
  - a sarcophagus with a gold mask and lapis almond eyes;
  - clear coin outlines on the heaps;
  - a tomb chest with a lid sun, a deeper indigo and a bigger gem;
  - solid gold locks;
  - a squat torch bowl;
  - wider astrolabe rings;
  - a throne with 8 broad rays;
  - stall wares and a raised counter and roof;
  - a wooden pulley;
  - cards with gold backs standing in a coin heap;
  - smooth painted edges.

## Checks
- Every prop is under budget.
- FBX, OBJ and GLB re-import with the same triangle counts and sizes, the pivot on the floor, 0 UV overlap and the atlas linked.
- 0 px of overlap between props, and every UV is inside 0 to 1.
- Game design looked at the lineup and the palace context next to the concepts: they match.

## Placing them in Studio
- Set `MeshPart.Size` from the manifest. Use the studio atlas as `TextureID`, with SmoothPlastic and Color white.
- Fire, sparkles and lights are Roblox effects, placed at the attachments:
  - FirePoint (torch);
  - SparklePoint (chests);
  - SunPoint (astrolabe).
- The scaffold is decor only (2.2 studs of headroom): it cannot be climbed.
- **Astrolabe:** it is the hero piece of room 165 in the concept. Game design suggests scaling it about ×1.6 in Studio, about 6 × 8 studs. Its texture is soft enough to allow it.

## Concerns
- The gold is colour only (one atlas, no metal maps), so it reads as painted gold.
- The sun on the tomb chest's lid is a little soft up close.
- The torch looks a bit like a chalice from straight in front.
- The market stall is sized against the 5-stud figure: it can be scaled up if the room needs it.
- The grade for sand and canvas (lightness ×0.82, saturation ×0.72) is a guess until the zone 2 lighting is measured in a Play session.
- How Roblox reads FBX units was not tested.

## Rebuild
From `_src/` in PowerShell:
1. `./run.ps1` (about a minute).
2. `./run.ps1 -Script lineup_render.py`, then `context_render.py`, then `qa_reimport.py`.
3. `python -I qa_uv.py` and `python -I make_manifest.py`.
