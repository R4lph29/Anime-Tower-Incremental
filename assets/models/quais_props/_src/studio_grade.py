"""Pre-grade the props' wood textures for the place's look.

The place grades everything (Lighting.ColorCorrection: saturation +0.2,
contrast +0.08, a warm tint; brightness 2.5), so the raw Blender textures came
out bright orange in Studio while the Blender renders show a soft brown.
Measured on the wood (mean of the orange-brown pixels, 2026-12-03):

    texture -> Studio : luminance x1.32, chroma x1.25 more (post, stack, barrel)
    texture -> Blender: luminance x0.73, chroma x0.77 of the luminance's

This keeps the hue and gives Studio the renders' saturation: each wood pixel
becomes LUM * L + (pixel - LUM) * C. Only orange-brown pixels move (a soft
mask on hue and saturation): the teal caps, indigo bands and limestone stay as
painted. Writes <Name>/<Name>_tex_studio.png next to each texture.

    python -I studio_grade.py <quais_props folder>
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image

# (luminance factor, chroma factor) per prop
GRADE = {
    "PierBorderPost": (0.75, 0.46),
    "PierBorderPost_End": (0.75, 0.46),
    "Crate_Wood": (0.75, 0.46),
    "CrateStack": (0.75, 0.46),
    "Barrel": (0.75, 0.46),
    "RopeCoil": (0.75, 0.46),
    # the golden crate must stay gold: a lighter touch
    "Crate_Gold": (0.88, 0.70),
}


def smoothstep(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def grade(path_in: Path, path_out: Path, lum_k: float, chroma_k: float) -> None:
    im = Image.open(path_in).convert("RGBA")
    a = np.asarray(im).astype(np.float64) / 255.0
    rgb, alpha = a[..., :3], a[..., 3:]
    mx, mn = rgb.max(-1), rgb.min(-1)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0.0)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    d = np.maximum(mx - mn, 1e-6)
    hue = np.where(
        mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)
    ) / 6.0
    # orange-brown-yellow: hue 0.01..0.17 (soft edges), saturation over 0.12
    mask = smoothstep(0.0, 0.025, hue) * (1 - smoothstep(0.15, 0.19, hue))
    mask *= smoothstep(0.08, 0.16, sat)
    lum = (0.299 * r + 0.587 * g + 0.114 * b)[..., None]
    graded = lum * lum_k + (rgb - lum) * chroma_k
    out = rgb + (graded - rgb) * mask[..., None]
    out = np.clip(np.concatenate([out, alpha], -1) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(path_out)


def main() -> None:
    root = Path(sys.argv[1])
    for name, (lk, ck) in GRADE.items():
        src = root / name / f"{name}_tex.png"
        dst = root / name / f"{name}_tex_studio.png"
        grade(src, dst, lk, ck)
        print("graded", dst)


if __name__ == "__main__":
    main()
