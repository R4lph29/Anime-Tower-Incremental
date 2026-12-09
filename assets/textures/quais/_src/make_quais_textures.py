"""Tileable surface textures for zone 1 "Les Quais" (decor pass, 2026-12-03).

Four MaterialVariant textures (decor-direction.md section 3), generated
procedurally so they are EXACTLY periodic on both axes: every layer is a
function of the pixel position on a torus (block layout modulo the tile,
wrap-around value noise, stamps folded back across the edges). Nothing comes
from an AI image or from the reference game.

Recipe after the rk-peinture skill: paint() in layers with a fixed seed:
base colour per block, large soft strokes near 40 degrees, secondary strokes
with irregular edges, local accents (pores, chips, cracks, knots, nails), a
lavender touch in the sheltered hollows (joints and their edge shadow), wood
strokes along the grain. One hue family per material, small value steps.

Colour spaces (rule 49)
- Limestone, sand and indigo slate are painted as the colour the player
  should SEE (the palette of docs/reference/decor-direction.md), then
  pre-graded: the colour map is the inverse of the place grade below.
- The wood is painted directly in the colour space of the props' graded
  textures (assets/models/quais_props/*/*_tex_studio.png, approved in Studio
  by the user), so the deck comes out the same brown as the pier props.

Place grade model (used to pre-grade and for the _graded previews). The place
has Lighting.ColorCorrection saturation +0.2, contrast +0.08, a warm tint and
Brightness 2.5. Calibrated on the raw Crate_Wood texture against the measured
"texture -> Studio: luminance x1.32, chroma x1.25 more"
(assets/models/quais_props/_src/studio_grade.py): exposure x1.33, contrast
+0.08 around 0.5, saturation +0.2, tint (1, 0.985, 0.97). The fit reproduces
x1.32 / x1.26; the tint value itself was not measured (assumed mild).

Normal maps are tangent space, OpenGL convention (green = up in the image),
which is what Roblox expects (MaterialVariant.NormalMap docs).

    python -I make_quais_textures.py <assets/textures/quais>            # all
    python -I make_quais_textures.py <assets/textures/quais> --variants # 3 seeds each
"""

from __future__ import annotations

import json
import math
import sys
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter

N = 1024  # texture size (px)
SPT = 16  # studs per tile, the same for all four: 64 px per stud everywhere
PX = N // SPT
LUMW = np.array([0.299, 0.587, 0.114])

GRADE_E = 1.33
GRADE_CONTRAST = 0.08
GRADE_SAT = 0.2
GRADE_TINT = np.array([1.0, 0.985, 0.97])

# seed picked per material after looking at the 3 variants at game distance
# (_src/variants_<Name>.png): the calmest even spread, no aligned clusters of
# warm/dark blocks that would show the 16-stud repeat on a long wall or floor.
SEEDS = {
    "LimestoneBlockQuai": 3,
    "WoodPlanksQuaiDeck": 3,
    "PavementQuaiSand": 3,
    "SlateTileQuaiIndigo": 1,
}

FONT = "C:/Windows/Fonts/segoeuib.ttf"

YY, XX = np.mgrid[0:N, 0:N].astype(np.float64)
XX += 0.5
YY += 0.5


# ---------------------------------------------------------------- helpers
def rgb(r: float, g: float, b: float) -> np.ndarray:
    return np.array([r, g, b], dtype=np.float64) / 255.0


def smoothstep(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def grade_forward(c: np.ndarray) -> np.ndarray:
    c1 = c * GRADE_E
    c2 = (c1 - 0.5) * (1.0 + GRADE_CONTRAST) + 0.5
    lum = (c2 @ LUMW)[..., None]
    c3 = lum + (c2 - lum) * (1.0 + GRADE_SAT)
    return np.clip(c3 * GRADE_TINT, 0.0, 1.0)


def grade_inverse(t: np.ndarray) -> np.ndarray:
    c3 = t / GRADE_TINT
    lum = (c3 @ LUMW)[..., None]
    c2 = lum + (c3 - lum) / (1.0 + GRADE_SAT)
    c1 = (c2 - 0.5) / (1.0 + GRADE_CONTRAST) + 0.5
    return np.clip(c1 / GRADE_E, 0.0, 1.0)


def vnoise(rng: np.random.Generator, kx: int, ky: int) -> np.ndarray:
    """Value noise with kx x ky lattice cells over the tile, wrapped: exact period N."""
    g = rng.random((ky, kx)) * 2.0 - 1.0
    fx = np.arange(N) * kx / N
    fy = np.arange(N) * ky / N
    x0 = np.floor(fx).astype(int)
    y0 = np.floor(fy).astype(int)
    tx = fx - x0
    ty = fy - y0
    tx = tx * tx * (3 - 2 * tx)
    ty = ty * ty * (3 - 2 * ty)
    x1 = (x0 + 1) % kx
    y1 = (y0 + 1) % ky
    a = g[np.ix_(y0, x0)]
    b = g[np.ix_(y0, x1)]
    c = g[np.ix_(y1, x0)]
    d = g[np.ix_(y1, x1)]
    top = a + (b - a) * tx[None, :]
    bot = c + (d - c) * tx[None, :]
    return top + (bot - top) * ty[:, None]


def fbm(rng: np.random.Generator, kx: int, ky: int, octaves: int = 4, gain: float = 0.5) -> np.ndarray:
    out = np.zeros((N, N))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        out += amp * vnoise(rng, kx * 2**o, ky * 2**o)
        tot += amp
        amp *= gain
    return out / tot


class Stamps:
    """Additive stamp canvas with a margin folded back on the opposite edges."""

    def __init__(self, pad: int = 48) -> None:
        self.p = pad
        self.a = np.zeros((N + 2 * pad, N + 2 * pad))

    def disk(self, x: float, y: float, r: float, value: float = 1.0, soft: float = 1.0) -> None:
        x %= N
        y %= N
        p = self.p
        x0, x1 = int(math.floor(x - r - 2)), int(math.ceil(x + r + 2))
        y0, y1 = int(math.floor(y - r - 2)), int(math.ceil(y + r + 2))
        yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float64)
        d = np.hypot(xx + 0.5 - x, yy + 0.5 - y)
        m = 1.0 - smoothstep(r - soft, r + soft, d)
        sub = self.a[y0 + p : y1 + p, x0 + p : x1 + p]
        np.maximum(sub, m * value, out=sub)

    def fold(self) -> np.ndarray:
        p, a = self.p, self.a
        core = a[p : p + N, p : p + N].copy()
        core[:p, :] = np.maximum(core[:p, :], a[p + N :, p : p + N])
        core[-p:, :] = np.maximum(core[-p:, :], a[:p, p : p + N])
        core[:, :p] = np.maximum(core[:, :p], a[p : p + N, p + N :])
        core[:, -p:] = np.maximum(core[:, -p:], a[p : p + N, :p])
        core[:p, :p] = np.maximum(core[:p, :p], a[p + N :, p + N :])
        core[:p, -p:] = np.maximum(core[:p, -p:], a[p + N :, :p])
        core[-p:, :p] = np.maximum(core[-p:, :p], a[:p, p + N :])
        core[-p:, -p:] = np.maximum(core[-p:, -p:], a[:p, :p])
        return core


# ---------------------------------------------------------------- layouts
@dataclass
class Block:
    x0: float  # origin of the local coords, tile px (may wrap)
    y0: float
    w: float
    h: float


@dataclass
class Layout:
    bid: np.ndarray
    lu: np.ndarray
    lv: np.ndarray
    bw: np.ndarray
    bh: np.ndarray
    blocks: list[Block]
    idx: list[np.ndarray] = field(default_factory=list)
    notes: dict = field(default_factory=dict)

    def __post_init__(self) -> None:
        flat = self.bid.ravel()
        order = np.argsort(flat, kind="stable")
        counts = np.bincount(flat, minlength=len(self.blocks))
        self.idx = np.split(order, np.cumsum(counts)[:-1])


def layout_running_bond(bw_st: int, bh_st: int) -> Layout:
    bw, bh = bw_st * PX, bh_st * PX
    nrows, ncols = N // bh, N // bw
    assert nrows % 2 == 0, "running bond needs an even number of rows per tile"
    row = (YY // bh).astype(int)
    off = (row % 2) * (bw / 2)
    xs = (XX - off) % N
    col = (xs // bw).astype(int)
    lu = xs - col * bw
    lv = YY - row * bh
    bid = row * ncols + col
    blocks = [Block(c * bw + (r % 2) * bw / 2, r * bh, bw, bh) for r in range(nrows) for c in range(ncols)]
    return Layout(bid, lu, lv, np.full((N, N), float(bw)), np.full((N, N), float(bh)), blocks)


def layout_grid(s_st: int) -> Layout:
    s = s_st * PX
    n = N // s
    col = (XX // s).astype(int)
    row = (YY // s).astype(int)
    blocks = [Block(c * s, r * s, s, s) for r in range(n) for c in range(n)]
    return Layout(row * n + col, XX - col * s, YY - row * s, np.full((N, N), float(s)), np.full((N, N), float(s)), blocks)


def layout_planks(rng: np.random.Generator, min_len: int = 3, max_len: int = 9, min_stagger: int = 2) -> Layout:
    """1-stud lanes along the image Y; planks run along X with staggered end joints on whole studs."""
    lanes = SPT

    def lane() -> tuple[int, list[int]]:
        while True:
            lens: list[int] = []
            while sum(lens) < SPT:
                lens.append(int(rng.integers(min_len, max_len + 1)))
            rest = SPT - sum(lens[:-1])
            if min_len <= rest <= max_len and len(lens) >= 2:
                lens[-1] = rest
                return int(rng.integers(0, SPT)), lens

    def joints(o: int, lens: list[int]) -> set[int]:
        js, x = set(), o
        for ln in lens:
            js.add(x % SPT)
            x += ln
        return js

    def far(a: set[int], b: set[int]) -> bool:
        return all(min((i - j) % SPT, (j - i) % SPT) >= min_stagger for i in a for j in b)

    # lane by lane, each one staggered against the previous; the last also against the first (wrap)
    for _ in range(2000):
        cfg = [lane()]
        js = [joints(*cfg[0])]
        ok = True
        for i in range(1, lanes):
            for _ in range(2000):
                cand = lane()
                jc = joints(*cand)
                if far(jc, js[-1]) and (i < lanes - 1 or far(jc, js[0])):
                    cfg.append(cand)
                    js.append(jc)
                    break
            else:
                ok = False
                break
        if ok:
            break
    else:  # pragma: no cover
        raise RuntimeError("no staggered plank layout found")

    bid = np.zeros((N, N), dtype=int)
    lu = np.zeros((N, N))
    bw = np.zeros((N, N))
    blocks: list[Block] = []
    for li, (o, lens) in enumerate(cfg):
        rows = slice(li * PX, (li + 1) * PX)
        xs = (XX[rows] - o * PX) % N
        ends = np.cumsum(lens) * PX
        starts = ends - np.array(lens) * PX
        k = np.searchsorted(ends, xs, side="right")
        base = len(blocks)
        bid[rows] = base + k
        lu[rows] = xs - starts[k]
        bw[rows] = np.array(lens, dtype=float)[k] * PX
        for ln, st in zip(lens, starts):
            blocks.append(Block(o * PX + st, li * PX, ln * PX, PX))
    lv = YY - (YY // PX) * PX
    lay = Layout(bid, lu, lv, bw, np.full((N, N), float(PX)), blocks)
    lay.notes = {"lanes": [{"offset_studs": o, "plank_lengths_studs": ls} for o, ls in cfg]}
    return lay


# ---------------------------------------------------------------- shapes
def face_depth(lay: Layout, joint: float, radius: float, wobble: np.ndarray) -> np.ndarray:
    """Signed depth (px) inside a block's visible face; negative in the joints."""
    hx = lay.bw / 2 - joint / 2
    hy = lay.bh / 2 - joint / 2
    px = np.abs(lay.lu - lay.bw / 2)
    py = np.abs(lay.lv - lay.bh / 2)
    qx = px - (hx - radius)
    qy = py - (hy - radius)
    outside = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0))
    inside = np.minimum(np.maximum(qx, qy), 0)
    return -(outside + inside - radius + wobble)


def height_to_normal(hpx: np.ndarray) -> np.ndarray:
    """Tangent-space normal, OpenGL (+Y = up in the image). Wrap-around differences."""
    dx = (np.roll(hpx, -1, 1) - np.roll(hpx, 1, 1)) / 2.0
    dr = (np.roll(hpx, -1, 0) - np.roll(hpx, 1, 0)) / 2.0  # rows go down
    n = np.dstack([-dx, dr, np.ones_like(hpx)])
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def encode_normal(n: np.ndarray) -> np.ndarray:
    out = np.empty_like(n)
    out[..., 0] = 127 + 127 * n[..., 0]
    out[..., 1] = 127 + 127 * n[..., 1]
    out[..., 2] = 127 + 128 * n[..., 2]
    return np.clip(np.round(out), 0, 255).astype(np.uint8)


PAINT_LIGHT = np.array([-0.55, 0.65, 1.0]) / np.linalg.norm([-0.55, 0.65, 1.0])  # top-left


def painted_shade(n: np.ndarray) -> np.ndarray:
    return n @ PAINT_LIGHT - PAINT_LIGHT[2]


# ---------------------------------------------------------------- strokes
def capsule(lu, lv, cx, cy, ang, hl, hw, soft, en, irregular):
    du, dv = lu - cx, lv - cy
    c, s = math.cos(ang), math.sin(ang)
    a = du * c + dv * s
    t = -du * s + dv * c
    d = np.hypot(a - np.clip(a, -hl, hl), t) + en * irregular
    return 1.0 - smoothstep(hw - soft, hw + soft, d)


def strokes(img, lay, rng, edge_noise, count, length, width, angle, angle_jit, delta, soft, irregular, tints, margin=0.08):
    """Soft strokes clipped to each block, in the block's local coords (periodic by construction)."""
    flat = img.reshape(-1, 3)
    lu_f, lv_f, en_f = lay.lu.ravel(), lay.lv.ravel(), edge_noise.ravel()
    for k, ids in enumerate(lay.idx):
        b = lay.blocks[k]
        lu, lv, en = lu_f[ids], lv_f[ids], en_f[ids]
        for _ in range(int(rng.integers(count[0], count[1] + 1))):
            cx = rng.uniform(margin, 1 - margin) * b.w
            cy = rng.uniform(margin, 1 - margin) * b.h
            ang = math.radians(angle + rng.uniform(-angle_jit, angle_jit))
            hl = rng.uniform(*length) / 2
            hw = rng.uniform(*width) / 2
            m = capsule(lu, lv, cx, cy, ang, hl, hw, soft, en, irregular)
            tint = tints[int(rng.integers(0, len(tints)))]
            amt = rng.uniform(*delta)
            mult = 1.0 + (np.asarray(tint) - 1.0) * amt / 0.05
            flat[ids] *= 1.0 + m[:, None] * (mult - 1.0)


def cracks(img, lay, rng, edge_noise, blocks_with, segs, seg_len, width, dark):
    flat = img.reshape(-1, 3)
    chosen = rng.choice(len(lay.blocks), size=blocks_with, replace=False)
    for k in chosen:
        ids = lay.idx[k]
        b = lay.blocks[k]
        lu, lv, en = lay.lu.ravel()[ids], lay.lv.ravel()[ids], edge_noise.ravel()[ids]
        x, y = rng.uniform(0.25, 0.75) * b.w, rng.uniform(0.2, 0.8) * b.h
        ang = rng.uniform(0, 2 * math.pi)
        m = np.zeros(len(ids))
        for _ in range(int(rng.integers(segs[0], segs[1] + 1))):
            ln = rng.uniform(*seg_len)
            ang += rng.uniform(-0.7, 0.7)
            nx, ny = x + math.cos(ang) * ln, y + math.sin(ang) * ln
            cx, cy = (x + nx) / 2, (y + ny) / 2
            m = np.maximum(m, capsule(lu, lv, cx, cy, ang, ln / 2, width / 2, 0.7, en, 0.6))
            x, y = nx, ny
        flat[ids] *= 1.0 - dark * m[:, None]


# ---------------------------------------------------------------- materials
@dataclass
class Result:
    color: np.ndarray  # final colour map, [0,1]
    normal: np.ndarray  # unit normals
    rough: np.ndarray  # [0,1]
    notes: dict


def finish(target, lay, depth, hpx, space, joint_col, joint_core, ao_w, ao_k, ao_tint, rough_face, rough_joint, notes, joint_noise):
    face_a = np.clip(depth + 0.5, 0.0, 1.0)[..., None]
    # sheltered hollow: shadow + lavender on the face edge
    ao = (1.0 - smoothstep(0.0, ao_w, depth)) * (depth > -0.5)
    target = target * (1.0 - ao_k * ao[..., None] * (1.0 - np.asarray(ao_tint)))
    # joint: grout colour, the lavender core at the joint centre
    core = smoothstep(0.0, 1.0, np.clip(-depth / 3.0, 0, 1))[..., None]
    jc = joint_col * (1 - core) + joint_core * core
    jc = jc * (1.0 + 0.05 * joint_noise[..., None])
    out = jc * (1 - face_a) + target * face_a
    color = out if space == "texture" else grade_inverse(out)
    normal = height_to_normal(hpx)
    rough = rough_face * face_a[..., 0] + rough_joint * (1 - face_a[..., 0])
    return Result(np.clip(color, 0, 1), normal, np.clip(rough, 0, 1), notes)


def make_limestone(seed: int) -> Result:
    rng = np.random.default_rng([seed, 11])
    lay = layout_running_bond(4, 2)
    wob = fbm(rng, 16, 16, 3) * 1.3
    en = fbm(rng, 32, 32, 3)
    depth = face_depth(lay, joint=8.0, radius=6.0, wobble=wob)
    t = np.clip(depth / 10.0, 0, 1)
    h = (1 - (1 - t) ** 2) * 9.0 + fbm(rng, 8, 8, 4) * 1.2 * (depth > 0)
    hpx = gaussian_filter(h, 0.8, mode="wrap")
    n = height_to_normal(hpx)

    base = rgb(216, 201, 163)  # #D8C9A3, on screen
    warm, cool = rgb(225, 199, 152), rgb(206, 199, 184)
    nb = len(lay.blocks)
    tv = rng.uniform(-0.9, 0.9, nb)
    val = 1.0 + rng.uniform(-0.035, 0.035, nb)
    cols = np.array([(base + (warm - base) * x if x > 0 else base + (cool - base) * -x) * v for x, v in zip(tv, val)])
    img = cols[lay.bid].copy()
    img *= (1.0 + 0.025 * fbm(rng, 4, 4, 3))[..., None]  # broad hand-painted wash
    strokes(img, lay, rng, en, (2, 3), (77, 166), (22, 45), -40, 10, (0.03, 0.05), 6, 6,
            [(1.05, 1.045, 1.03), (0.955, 0.955, 0.975)])
    strokes(img, lay, rng, en, (3, 6), (26, 64), (8, 16), -40, 14, (0.04, 0.07), 2, 4,
            [(1.06, 1.05, 1.03), (0.95, 0.945, 0.965)])
    cracks(img, lay, rng, en, 4, (3, 5), (8, 18), 2.2, 0.16)
    pores = Stamps()
    for _ in range(320):
        pores.disk(rng.uniform(0, N), rng.uniform(0, N), rng.uniform(1.2, 2.6), 1.0, 0.8)
    img *= (1.0 - 0.09 * pores.fold())[..., None]
    img *= (1.0 + 0.45 * painted_shade(n))[..., None]
    return finish(img, lay, depth, hpx, "screen",
                  rgb(150, 138, 132), rgb(122, 110, 134), 6.0, 0.10, (0.97, 0.95, 1.03),
                  0.86 + 0.05 * fbm(rng, 16, 16, 3), 0.96,
                  {"blocks_studs": "4 x 2, running bond (odd rows offset 2 studs)", "joint_px": 8, "bevel_px": 10},
                  fbm(rng, 64, 64, 2))


def make_wood(seed: int) -> Result:
    rng = np.random.default_rng([seed, 22])
    lay = layout_planks(rng)
    wob = fbm(rng, 16, 16, 3) * 0.6
    en = fbm(rng, 32, 32, 3)
    depth = face_depth(lay, joint=5.0, radius=2.5, wobble=wob)
    nb = len(lay.blocks)

    # grain along the planks (X): stretched noise, a random phase per plank
    phase = rng.uniform(0, 10, nb)[lay.bid]
    freq = rng.uniform(2.6, 4.2, nb)[lay.bid]
    warp = fbm(rng, 4, 48, 3)
    g = np.sin(2 * math.pi * (lay.lv / PX * freq + 0.55 * warp + phase))
    lines = smoothstep(0.80, 0.97, g)
    bands = fbm(rng, 6, 96, 3)

    t = np.clip(depth / 4.0, 0, 1)
    h = (1 - (1 - t) ** 2) * 3.5 - 0.35 * lines * (depth > 0)
    nails = Stamps()
    for b in lay.blocks:
        for end in (0.22 * PX, b.w - 0.22 * PX):
            for fy in (0.28, 0.72):
                nails.disk(b.x0 + end, b.y0 + fy * PX, 3.3, 1.0, 0.8)
    nail_m = nails.fold()
    h = h + 1.6 * nail_m
    hpx = gaussian_filter(h, 0.7, mode="wrap")
    n = height_to_normal(hpx)

    # browns in the props' graded texture space (Crate_Wood/PierBorderPost _tex_studio)
    sw = np.array([rgb(118, 92, 68), rgb(108, 83, 61), rgb(127, 99, 73), rgb(101, 78, 57), rgb(134, 106, 79)])
    pick = rng.integers(0, len(sw), nb)
    val = 1.0 + rng.uniform(-0.03, 0.03, nb)
    img = (sw[pick] * val[:, None])[lay.bid].copy()
    img *= (1.0 + 0.05 * bands)[..., None]
    img *= (1.0 - 0.10 * lines)[..., None]
    strokes(img, lay, rng, en, (2, 4), (96, 256), (10, 22), 0, 2, (0.04, 0.06), 4, 3,
            [(1.05, 1.05, 1.04), (0.95, 0.945, 0.94)], margin=0.05)
    # end grain: a little darker near each plank end
    endd = np.minimum(lay.lu, lay.bw - lay.lu)
    img *= (1.0 - 0.07 * (1 - smoothstep(0, 0.35 * PX, endd)))[..., None]
    # knots in about one plank in eight
    flat = img.reshape(-1, 3)
    for k in rng.choice(nb, size=max(2, nb // 8), replace=False):
        ids = lay.idx[k]
        b = lay.blocks[k]
        lu, lv = lay.lu.ravel()[ids], lay.lv.ravel()[ids]
        cx, cy = rng.uniform(0.25, 0.75) * b.w, rng.uniform(0.35, 0.65) * PX
        d = np.hypot((lu - cx) / 1.8, lv - cy)
        ring = 1 - smoothstep(6.0, 8.0, d)
        core = 1 - smoothstep(2.5, 4.0, d)
        flat[ids] *= (1 - 0.14 * ring - 0.18 * core)[:, None]
    img *= (1.0 + 0.35 * painted_shade(n))[..., None]
    nail_col = rgb(56, 50, 56)
    img = img * (1 - nail_m[..., None]) + nail_col * nail_m[..., None]
    res = finish(img, lay, depth, hpx, "texture",
                 rgb(46, 33, 26), rgb(38, 28, 30), 4.0, 0.12, (0.98, 0.96, 1.02),
                 0.78 + 0.05 * lines - 0.30 * nail_m, 0.95,
                 {"planks": "1 stud wide, lengths 3-9 studs, end joints on whole studs, staggered >= 2 studs",
                  "joint_px": 5, "bevel_px": 4, **lay.notes},
                 fbm(rng, 64, 64, 2))
    return res


def make_pavement(seed: int) -> Result:
    rng = np.random.default_rng([seed, 33])
    lay = layout_grid(4)
    wob = fbm(rng, 16, 16, 3) * 1.5
    en = fbm(rng, 32, 32, 3)
    depth = face_depth(lay, joint=5.0, radius=28.0, wobble=wob)
    t = np.clip(depth / 20.0, 0, 1)
    h = np.sqrt(1 - (1 - t) ** 2) * 9.0 + fbm(rng, 8, 8, 4) * 1.5 * (depth > 0)
    hpx = gaussian_filter(h, 1.0, mode="wrap")
    n = height_to_normal(hpx)

    sw = np.array([rgb(207, 183, 136), rgb(214, 182, 128), rgb(212, 192, 150), rgb(198, 176, 134)])
    nb = len(lay.blocks)
    pick = rng.integers(0, len(sw), nb)
    val = 1.0 + rng.uniform(-0.035, 0.035, nb)
    img = (sw[pick] * val[:, None])[lay.bid].copy()
    img *= (1.0 + 0.03 * fbm(rng, 4, 4, 3))[..., None]
    strokes(img, lay, rng, en, (3, 4), (96, 192), (32, 64), -40, 12, (0.03, 0.05), 8, 8,
            [(1.045, 1.04, 1.03), (0.955, 0.95, 0.96)])
    strokes(img, lay, rng, en, (6, 10), (24, 60), (8, 18), -40, 15, (0.04, 0.06), 2, 4,
            [(1.05, 1.045, 1.03), (0.95, 0.945, 0.96)])
    dark, light = Stamps(), Stamps()
    for _ in range(700):
        dark.disk(rng.uniform(0, N), rng.uniform(0, N), rng.uniform(1.0, 2.4), 1.0, 0.7)
    for _ in range(350):
        light.disk(rng.uniform(0, N), rng.uniform(0, N), rng.uniform(1.0, 2.0), 1.0, 0.7)
    img *= (1.0 - 0.13 * dark.fold() + 0.07 * light.fold())[..., None]
    # worn centre: each paver a touch lighter in its middle
    cdist = np.hypot(lay.lu / lay.bw - 0.5, lay.lv / lay.bh - 0.5)
    img *= (1.0 + 0.025 * (1 - smoothstep(0.0, 0.5, cdist)))[..., None]
    img *= (1.0 + 0.35 * painted_shade(n))[..., None]
    return finish(img, lay, depth, hpx, "screen",
                  rgb(112, 94, 76), rgb(98, 86, 96), 8.0, 0.08, (0.97, 0.95, 1.03),
                  0.90 + 0.04 * fbm(rng, 16, 16, 3), 0.97,
                  {"pavers_studs": "4 x 4, square grid", "joint_px": 5, "corner_radius_px": 28, "bevel_px": 20},
                  fbm(rng, 64, 64, 2))


def make_slate(seed: int) -> Result:
    rng = np.random.default_rng([seed, 44])
    lay = layout_grid(2)
    wob = fbm(rng, 16, 16, 3) * 0.6
    en = fbm(rng, 32, 32, 3)
    depth = face_depth(lay, joint=4.0, radius=5.0, wobble=wob)
    t = np.clip(depth / 8.0, 0, 1)
    h = t * 6.0 + fbm(rng, 16, 16, 4) * 0.6 * (depth > 0)
    hpx = gaussian_filter(h, 0.7, mode="wrap")
    n = height_to_normal(hpx)

    sw = np.array([rgb(61, 56, 128), rgb(64, 58, 134), rgb(57, 53, 120), rgb(66, 61, 138), rgb(59, 57, 126)])
    nb = len(lay.blocks)
    pick = rng.integers(0, len(sw), nb)
    val = 1.0 + rng.uniform(-0.04, 0.04, nb)
    img = (sw[pick] * val[:, None])[lay.bid].copy()
    # a soft sheen per tile, lighter top-left
    sheen = (0.5 - lay.lu / lay.bw) * 0.5 + (0.5 - lay.lv / lay.bh) * 0.5
    img *= (1.0 + 0.06 * sheen)[..., None]
    strokes(img, lay, rng, en, (3, 5), (32, 72), (10, 22), -40, 12, (0.03, 0.05), 3, 4,
            [(0.96, 0.96, 0.97), (1.03, 1.03, 1.05)])
    strokes(img, lay, rng, en, (2, 4), (51, 115), (4, 9), -35, 6, (0.06, 0.09), 1.2, 2,
            [(1.07, 1.07, 1.10)])
    img *= (1.0 + 0.5 * painted_shade(n))[..., None]
    return finish(img, lay, depth, hpx, "screen",
                  rgb(30, 27, 62), rgb(24, 21, 52), 3.0, 0.12, (0.96, 0.95, 1.0),
                  0.62 + 0.06 * fbm(rng, 16, 16, 3), 0.90,
                  {"tiles_studs": "2 x 2, square grid", "joint_px": 4, "bevel_px": 8},
                  fbm(rng, 64, 64, 2))


MATERIALS = {
    "LimestoneBlockQuai": ("Limestone", make_limestone, "screen",
                           "Limestone #D8C9A3 on screen; per block warm (225,199,152) / cool (206,199,184), up to 90% of the way, and value +-3.5%; grout warm grey (150,138,132) with a lavender core (122,110,134)."),
    "WoodPlanksQuaiDeck": ("WoodPlanks", make_wood, "texture",
                           "Browns taken from the pier props' graded textures (texture space, rule 49): planks (101..134, 78..106, 57..79); seams (46,33,26); iron nails (56,50,56)."),
    "PavementQuaiSand": ("Pavement", make_pavement, "screen",
                         "Sand (207,183,136) on screen with warm/pale/dusky pavers +-3.5%; thin dark joints (112,94,76) with a lavender core (98,86,96); speckles."),
    "SlateTileQuaiIndigo": ("Slate", make_slate, "screen",
                            "Indigo #3D3880 on screen, tiles from (57,53,120) to (66,61,138); joints (30,27,62) to (24,21,52); light strata strokes."),
}


# ---------------------------------------------------------------- outputs
def to_img(a: np.ndarray) -> Image.Image:
    return Image.fromarray(np.clip(np.round(a * 255.0), 0, 255).astype(np.uint8))


PREVIEW_LIGHT = np.array([0.25, 0.45, 1.0]) / np.linalg.norm([0.25, 0.45, 1.0])


def in_place(color: np.ndarray, normal: np.ndarray) -> np.ndarray:
    """What the place should show: the colour map lit through its normal map, then graded."""
    lam = np.clip(normal @ PREVIEW_LIGHT, 0, 1) / PREVIEW_LIGHT[2]
    return grade_forward(color * (0.72 + 0.28 * lam)[..., None])


def seam_metric(a: np.ndarray) -> dict:
    """Mean |difference| across the wrap edge, vs the same at the half-tile line (control:
    every layout has the same joint phase there, so a seamless tile gives about the same
    number) and vs all neighbouring interior columns/rows."""
    a = a.astype(np.float64)
    h = N // 2
    r = lambda v: round(float(v), 3)  # noqa: E731
    return {
        "wrap_x": r(np.abs(a[:, 0] - a[:, -1]).mean()),
        "half_tile_x": r(np.abs(a[:, h] - a[:, h - 1]).mean()),
        "interior_x": r(np.abs(a[:, 1:] - a[:, :-1]).mean()),
        "wrap_y": r(np.abs(a[0, :] - a[-1, :]).mean()),
        "half_tile_y": r(np.abs(a[h, :] - a[h - 1, :]).mean()),
        "interior_y": r(np.abs(a[1:, :] - a[:-1, :]).mean()),
    }


def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT, size)


def labelled(img: Image.Image, text: str, size: int = 28) -> Image.Image:
    bar = size + 20
    out = Image.new("RGB", (img.width, img.height + bar), (24, 22, 40))
    out.paste(img, (0, bar))
    ImageDraw.Draw(out).text((12, 8), text, font=font(size), fill=(235, 232, 245))
    return out


def write_material(out_root: Path, name: str, res: Result) -> dict:
    d = out_root / name
    d.mkdir(parents=True, exist_ok=True)
    col8 = np.clip(np.round(res.color * 255), 0, 255).astype(np.uint8)
    Image.fromarray(col8).save(d / f"{name}_color.png", optimize=True)
    nrm8 = encode_normal(res.normal)
    Image.fromarray(nrm8).save(d / f"{name}_normal.png", optimize=True)
    rgh8 = np.clip(np.round(res.rough * 255), 0, 255).astype(np.uint8)
    Image.fromarray(rgh8, "L").save(d / f"{name}_roughness.png", optimize=True)

    tiled = Image.fromarray(np.tile(col8, (3, 3, 1))).resize((2048, 2048), Image.LANCZOS)
    tiled.save(d / f"{name}_tile3x3.png", optimize=True)

    raw2 = to_img(np.tile(res.color, (2, 2, 1))).resize((1024, 1024), Image.LANCZOS)
    graded2 = to_img(np.tile(in_place(res.color, res.normal), (2, 2, 1))).resize((1024, 1024), Image.LANCZOS)
    pair = Image.new("RGB", (2048, 1024 + 56), (24, 22, 40))
    pair.paste(labelled(raw2, "colour map as authored (2 x 2 tiles = 32 x 32 studs)"), (0, 0))
    pair.paste(labelled(graded2, "simulated in place: normal-lit, place grade"), (1024, 0))
    pair.save(d / f"{name}_graded.png", optimize=True)

    return {
        "color": seam_metric(col8),
        "normal": seam_metric(nrm8),
        "roughness": seam_metric(rgh8),
    }


def make_sheet(out_root: Path, names: list[str]) -> None:
    cell = 600
    pad = 24
    head = 110
    w = len(names) * (cell + pad) + pad
    h = head + 2 * (cell + 40) + pad + 40
    sheet = Image.new("RGB", (w, h), (20, 18, 34))
    dr = ImageDraw.Draw(sheet)
    dr.text((pad, 14), "Les Quais - tiled surface textures (3 x 3 tiles = 48 x 48 studs each)", font=font(34), fill=(240, 236, 250))
    dr.text((pad, 58), "top: colour map as authored   |   bottom: simulated in place (normal-lit, place grade)", font=font(22), fill=(190, 186, 210))
    for i, name in enumerate(names):
        base, _, _, _ = MATERIALS[name]
        x = pad + i * (cell + pad)
        d = out_root / name
        raw = Image.open(d / f"{name}_tile3x3.png").resize((cell, cell), Image.LANCZOS)
        g = Image.open(d / f"{name}_color.png")
        col = np.asarray(g).astype(np.float64) / 255
        nrm = (np.asarray(Image.open(d / f"{name}_normal.png")).astype(np.float64) - 127) / 127
        nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
        graded = to_img(np.tile(in_place(col, nrm), (3, 3, 1))).resize((cell, cell), Image.LANCZOS)
        dr.text((x, head - 8), f"{name}", font=font(26), fill=(240, 236, 250))
        sheet.paste(raw, (x, head + 30))
        sheet.paste(graded, (x, head + 30 + cell + 40))
        dr.text((x, head + 30 + cell + 6), f"{base} - StudsPerTile {SPT} - Regular", font=font(22), fill=(190, 186, 210))
    sheet.save(out_root / "sheet.png", optimize=True)


def make_variants(out_root: Path) -> None:
    src = out_root / "_src"
    src.mkdir(parents=True, exist_ok=True)
    for name, (_, fn, _, _) in MATERIALS.items():
        cols = []
        for seed in (1, 2, 3):
            res = fn(seed)
            far = to_img(np.tile(in_place(res.color, res.normal), (2, 2, 1))).resize((768, 768), Image.LANCZOS)
            c8 = to_img(np.tile(res.color, (2, 2, 1)))
            close = c8.crop((1024 - 192, 1024 - 192, 1024 + 192, 1024 + 192)).resize((768, 768), Image.NEAREST)
            col = Image.new("RGB", (768, 768 * 2 + 60), (24, 22, 40))
            col.paste(far, (0, 60))
            col.paste(close, (0, 60 + 768))
            ImageDraw.Draw(col).text((10, 12), f"seed {seed}", font=font(30), fill=(240, 236, 250))
            cols.append(col)
            print(f"  {name} seed {seed}")
        sheet = Image.new("RGB", (3 * 768 + 4 * 16, cols[0].height + 70), (16, 14, 28))
        ImageDraw.Draw(sheet).text((16, 14), f"{name}: 3 seeds. Top: 2x2 tiles in place (game distance). Bottom: tile corner x2, the 4 tiles meet in the middle.",
                                   font=font(24), fill=(230, 226, 240))
        for i, c in enumerate(cols):
            sheet.paste(c, (16 + i * (768 + 16), 60))
        sheet.save(src / f"variants_{name}.png", optimize=True)


def main() -> None:
    out_root = Path(sys.argv[1])
    if "--variants" in sys.argv:
        make_variants(out_root)
        return
    manifest = {
        "zone": "Les Quais (zone 1)",
        "generated_by": "assets/textures/quais/_src/make_quais_textures.py",
        "size_px": N,
        "studs_per_tile": SPT,
        "px_per_stud": PX,
        "material_pattern": "Regular (Organic would scramble the tiling and break the joint grid)",
        "normal_map": "tangent space, OpenGL convention (+Y green = up in the image), as Roblox expects; flat = (127,127,255)",
        "roughness_map": "grayscale, black smooth, white rough",
        "grade_model": {
            "exposure": GRADE_E, "contrast": GRADE_CONTRAST, "saturation": GRADE_SAT,
            "tint": GRADE_TINT.tolist(),
            "note": "calibrated on the props' raw wood against the measured x1.32 luminance / x1.25 chroma; tint assumed",
        },
        "upload": "NOT uploaded (rule 48). Ids are REPLACE_ME in tools/studio/material_variants_quais.luau.",
        "textures": [],
    }
    for name, (base, fn, space, notes) in MATERIALS.items():
        seed = SEEDS[name]
        res = fn(seed)
        seams = write_material(out_root, name, res)
        print(name, "seed", seed, seams["color"])
        manifest["textures"].append({
            "name": name,
            "base_material": base,
            "studs_per_tile": SPT,
            "material_pattern": "Regular",
            "seed": seed,
            "colour_space": "painted as seen on screen, then pre-graded (inverse of the place grade)" if space == "screen"
            else "painted in the props' graded texture space (same browns as the pier props)",
            "files": {
                "color": f"{name}/{name}_color.png",
                "normal": f"{name}/{name}_normal.png",
                "roughness": f"{name}/{name}_roughness.png",
                "tile3x3": f"{name}/{name}_tile3x3.png",
                "graded": f"{name}/{name}_graded.png",
            },
            "layout": res.notes,
            "colour_notes": notes,
            "seam_check_mean_abs_diff_0_255": seams,
        })
    make_sheet(out_root, list(MATERIALS))
    (out_root / "textures.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print("wrote", out_root / "textures.json")


if __name__ == "__main__":
    main()
