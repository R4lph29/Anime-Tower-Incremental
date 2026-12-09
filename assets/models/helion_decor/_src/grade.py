"""grade.py -- pre-grade the Helion decor atlas for the place (rule 49). Pure numpy, so
both Blender (helion_props.py) and plain CPython (studio_grade.py) use it.
Copied from assets/models/quais_decor/_src/grade.py; the classes are the Helion ones
(helion_lib.GRADE_CLASS). The zone 2 lighting is not measured yet: the factors follow
the zone 1 measures and must be checked in Studio before the upload.

The place grades every colour (Lighting.ColorCorrection: saturation +0.2,
contrast +0.08, a warm tint; Brightness 2.5). quais_props/_src/studio_grade.py
measured it on the wood: texture -> Studio is luminance x1.32 and chroma x1.25,
and it answered with LUM * L + (pixel - LUM) * C on orange-brown pixels found by
a hue mask.

Same formula here, but the mask is the MATERIAL: the painter writes a grade class
per texel (helion_lib.GRADE_CLASS), so a coral pink-orange is not mistaken for
wood and a turquoise band painted on an oar blade keeps its colour.
"""
import numpy as np

# class: (luminance factor, chroma factor)
FACTORS = {
    0: (1.00, 1.00),   # keep: lapis, lapis cloth, teal gem, cactus, flower (as painted)
    1: (0.82, 0.62),   # clay: terracotta, the most saturated warm
    2: (0.88, 0.70),   # warm accents: gold, brass, warm glass (Crate_Gold's lighter touch)
    3: (0.95, 0.80),   # pale: sandstone and sand, a light touch
}
NAMES = {0: "keep", 1: "clay", 2: "warm", 3: "pale"}


def grade(srgb, cmap):
    """srgb (H, W, 3) floats 0..1 (display-encoded), cmap (H, W) int classes."""
    lk = np.ones(cmap.shape)
    ck = np.ones(cmap.shape)
    for c, (l, k) in FACTORS.items():
        m = cmap == c
        lk[m] = l
        ck[m] = k
    lum = (0.299 * srgb[..., 0] + 0.587 * srgb[..., 1] + 0.114 * srgb[..., 2])[..., None]
    out = lum * lk[..., None] + (srgb - lum) * ck[..., None]
    return np.clip(out, 0.0, 1.0)


def fill_classes(cmap, hit, rounds=24):
    """Grow each painted texel's class into the gutter (nearest-ish), so the dilated
    padding of the atlas is graded like the island it belongs to."""
    out, filled = cmap.copy(), hit.copy()
    for _ in range(rounds):
        grow = np.zeros_like(filled)
        for ax, sh in ((0, 1), (0, -1), (1, 1), (1, -1)):
            nb_f = np.roll(filled, sh, axis=ax)
            nb_c = np.roll(out, sh, axis=ax)
            take = (~filled) & (~grow) & nb_f
            out[take] = nb_c[take]
            grow |= take
        if not grow.any():
            break
        filled |= grow
    return out
