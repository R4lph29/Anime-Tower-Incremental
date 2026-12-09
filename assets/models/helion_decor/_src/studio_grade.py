"""Re-grade the Helion decor atlas (copied from quais_decor/_src/studio_grade.py) for the place (rule 49) in plain CPython.

helion_props.py already writes atlas/HelionDecor_atlas_studio.png at build time.
Run this after a HAND EDIT of the raw atlas (atlas/HelionDecor_atlas.png), so the
Roblox file follows without a Blender rebuild. Same formula and factors as the
build (grade.py): LUM * L + (pixel - LUM) * C per material class; the class of
each texel is read from atlas/HelionDecor_gradeclass.png (class = value // 60:
0 keep, 1 clay, 2 gold/brass/glass, 3 sandstone and sand).

    python -I studio_grade.py            -> writes atlas/HelionDecor_atlas_studio.png
    python -I studio_grade.py --check    -> grades to memory and compares with the
                                            existing _studio file (no write)
"""
import os, sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import grade as G  # noqa: E402

KIT = os.path.dirname(HERE)
RAW = os.path.join(KIT, "atlas", "HelionDecor_atlas.png")
CLS = os.path.join(KIT, "atlas", "HelionDecor_gradeclass.png")
OUT = os.path.join(KIT, "atlas", "HelionDecor_atlas_studio.png")


def main():
    raw = np.asarray(Image.open(RAW).convert("RGB")).astype(np.float64) / 255.0
    cv = np.asarray(Image.open(CLS).convert("L")).astype(np.int32)
    hit = (cv % 60) == 15                     # painted texels carry +15 on top of class * 60
    cmap = G.fill_classes(cv // 60, hit, 1024)  # gutters take the class of the nearest island
    out = G.grade(raw, cmap)
    img = (np.clip(out, 0, 1) * 255.0 + 0.5).astype(np.uint8)
    counts = {G.NAMES[c]: int((cmap == c).sum()) for c in sorted(G.FACTORS)}
    if "--check" in sys.argv:
        cur = np.asarray(Image.open(OUT).convert("RGB")).astype(np.int32)
        d = np.abs(cur - img.astype(np.int32)).max(-1)
        # inside the UV islands the two must agree (rounding only); the padding differs by
        # construction (the build dilates AFTER grading, this grades the dilated raw file)
        print("STUDIO_GRADE_CHECK", dict(classes=counts,
                                         islands=dict(max_diff=int(d[hit].max()), px_over_2=int((d[hit] > 2).sum()),
                                                      texels=int(hit.sum())),
                                         padding=dict(max_diff=int(d[~hit].max()),
                                                      px_over_2=int((d[~hit] > 2).sum()))))
        return
    Image.fromarray(img, "RGB").save(OUT)
    print("STUDIO_GRADE", OUT, counts)


main()
