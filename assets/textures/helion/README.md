# Helion Sands (zone 2) - tileable surface textures

Made from the owner-validated concept sheet `ui/concepts/zone2/10_textures_sheet.png`, the palette of `docs/design/zone2-helion-sands.md` section 2, and the zone 1 recipe (`assets/textures/quais/`). Local only: nothing is uploaded (rule 48).

Rebuild everything (about 1 min):

    python -I assets/textures/helion/_src/make_helion_textures.py

## Files

One folder per MaterialVariant. Every map is 1024 x 1024 px.

| File | What it is |
|---|---|
| `<Name>_color.png` | The colour as it should LOOK in game (the concept). |
| `<Name>_color_studio.png` | **The colour map to upload.** It is lighter and less saturated, because Studio renders maps darker and more saturated. |
| `<Name>_normal.png` | Tangent-space normal map, OpenGL convention (green = up in the image), the one Roblox expects. Flat = (127, 127, 255). |
| `<Name>_roughness.png` | Grayscale roughness: black is smooth, white is rough. |
| `<Name>_tile3x3.png` | Preview only: 3 x 3 tiles, raw on the left and studio on the right. |
| `GoldTrimHelion_metalness.png` | Optional. Without it the brass reads as painted metal. With it, the look depends on the place's reflections. |
| `HelionStairLanding_sundisk(_studio).png` | Decal with a transparent background: a golden sun disk with 8 long and 8 short rays, for the centre of a landing (about 6 x 6 studs). It does not tile. |

Other files:
- `textures.json`: for each texture, the base material, studs per tile, files, method notes and the seam numbers.
- `sheet.png`: every texture tiled 3 x 3, raw and studio side by side, plus the decal.
- `_src/`: the script and the nine swatches cropped from the concept sheet.

| Name | Swatch | Base | StudsPerTile | Pattern |
|---|---|---|---|---|
| SandstoneBlockHelion | 1 | Limestone | 16 | blocks 4 x 2 studs, running bond |
| SandstoneFriezeHelion | 2 | Limestone | 8 | frieze band, tiles along X (see below) |
| LapisTileHelion | 3 | Slate | 16 | tiles 2 x 2 studs, light cyan grout, #1F7A78 |
| SandstoneSideHelion | 4 | Limestone | 16 | smooth sandstone, #D9B47A |
| PaverSandHelion | 5 | Pavement | 16 | pavers 4 x 4 studs |
| SandFloorHelion | 6 | Sand | 16 | ripples, 5 per tile (3.2 studs apart) |
| StripedClothHelion | 7 | Fabric | 16 | stripes 2 studs wide, lapis-teal #1F7A78 on sand |
| GoldTrimHelion | 8 | Metal | 8 | brushed brass |
| TombStoneHelion | 9 | Slate | 16 | dark blocks 4 x 2 studs, running bond |
| HelionStairTread | 3 | Slate | 16 | lapis tiles 4 x 4 studs, soft teal joints |
| HelionStairRiser | 4 | Limestone | 8 | light smooth sandstone (#E4C48C) |
| HelionStairLanding | 5 | Pavement | 16 | light sandstone pavers 4 x 4 studs, plus the sun disk decal |

Use Regular pattern, not Organic: Organic would scramble the tiling and break the joint grid.

**Frieze rows.** These are image rows from the top, at StudsPerTile 8 (128 px per stud):
- top gold rail: px 300 to 380 (studs 2.34 to 2.97);
- lapis band: px 380 to 644 (studs 2.97 to 5.03);
- bottom gold rail: px 644 to 724 (studs 5.03 to 5.66).

Sandstone fills the rest. A world-aligned frieze part therefore has to sit at those heights modulo 8 studs, or you can use a Texture with `OffsetStudsV`. There are 3 triangles per tile, 2.67 studs each.

## How the textures were made (seamless by construction)

- **Blocks, tiles and pavers** (SandstoneBlock, TombStone, PaverSand, LapisTile, StairTread, StairLanding):
  - The grid is rebuilt procedurally on whole studs, so it wraps exactly.
  - The joints of each swatch are found automatically. Each new block FACE is then a window cut from inside one painted face of the swatch, clear of its joints and rims, randomly placed and sometimes mirrored, and stretched onto the block.
  - The bevel, rim light, contact shadow and joints are procedural. Their colours are measured from the swatch's own joint pixels.
  - Nothing is cross-faded: a pixel depends only on its block and its position inside the block.
  - Faces reused:

    | Texture | Source faces | Uses per face |
    |---|---|---|
    | SandstoneBlock | 15 | 2 to 3 |
    | TombStone | 6 | 5 to 6 |
    | LapisTile | 9 | 6 to 8 |
    | StairTread | 9 | 1 to 2 |
    | PaverSand, StairLanding | 16 | 1 |

    Neighbouring blocks never share a source face.
- **Frieze**:
  - Procedural geometry: two rails, a zigzag of struts, a recessed lapis band and a raised sandstone lip.
  - It is shaded through a height field.
  - The gold is rank-mapped onto the colour ramp of the swatch's own gold pixels. The lapis is painted patches on the lapis tiles' teal ramp.
- **Sun disk**: drawn the same way (rays, dome, ring groove, a thin dark outline), with the same gold ramp and a #FFD45A centre.
- **Organic surfaces**:
  - The smooth sandstone (Side, Riser, and the frieze background) is swatch 4 upscaled 2.5 times. It is made periodic by an offset blend along a noisy contour, first in X then in Y. Fine grain is then added at full resolution.
  - The sand ripples, brushed brass and striped cloth are procedural on the torus, with whole numbers of ripples, stripes and threads per tile. Their colours are rank-mapped onto the swatch's colour ramp. The cloth's navy is recoloured to #1F7A78 and keeps its value variation.

**Checked:**
- The wrap-edge pixel differences equal the interior and half-tile ones for every map (`seam_check_mean_abs_diff_0_255` in `textures.json`).
- Every 3 x 3 tiling on `sheet.png` was looked at, and the tile junctions were looked at 1:1.
- No seam and no ghosting is visible.

## Studio grade (`_color_studio.png`)

Studio renders MaterialVariant maps darker and about twice as saturated, and the darker the map, the more it loses (`docs/reference/decor-direction.md` section 3). The grade compensates:

    L  = 0.299 R + 0.587 G + 0.114 B
    L' = L ^ 0.55                              (lifts dark texels more than light ones)
    out = L' + (colour - L) * (L' / L) * 0.55  (relative saturation x0.55)

- Gamma 0.55 gives the same lift as the zone 1 v2 maps uploaded on 2026-12-04. Fitted on those files: x1.35 limestone, x1.30 pavement, x1.50 wood, x2.20 slate.
- On these maps the mean-luminance lift is x1.12 (light riser) to x1.59 (dark tomb). The teal goes from (39, 127, 125) to (99, 175, 173), and the wall sandstone from (223, 155, 85) to (239, 193, 147).
- Both numbers are constants at the top of the script (`STUDIO_GAMMA`, `STUDIO_CHROMA`).

## What is not done, or is a choice to confirm

- **Not checked in Studio.** This was not allowed in this task, so the grade is a model. On the first upload, measure one wall against a white SmoothPlastic panel, as in zone 1, and adjust the two constants.
- **Frieze colour.** The lapis uses the palette's lapis-teal #1F7A78, as in concepts 01 and 03 and the design doc's "frises", instead of the swatch's bluer lapis (about (30, 95, 129)). Changing it is one line (`lapis_ramp`).
- **GoldTrim rails.** The two border rails of swatch 8 are left out. A trim material has to read the same at any part size, so this is a plain brushed field.
- **Riser and side.** Both are smooth sandstone. The riser is lighter and meant at StudsPerTile 8 for finer detail. It has no joints, because block courses would not line up with the 2.25-stud rise.
- **Detail is softer than the concept up close.**
  - The smooth sandstone and the pavers' faces are the swatch upscaled 2 to 2.5 times. Procedural grain is added on top, but they are still a bit soft up close.
  - The tomb faces come from only 6 painted faces, so a careful eye may spot a reused face on a large wall.
