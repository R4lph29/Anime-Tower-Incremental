"""Tileable surface textures for zone 2 "Helion Sands" (2026-12-09).

Source: the owner-validated concept sheet ui/concepts/zone2/10_textures_sheet.png
(nine swatches, cropped into _src/swatches/ by this script), plus the palette of
docs/design/zone2-helion-sands.md section 2 and the zone 1 recipe
(assets/textures/quais/_src/make_quais_textures.py).

Every map is EXACTLY periodic on both axes. Three methods, by kind of surface:

1. Block surfaces (walls, tomb, pavers, lapis tiles, the stair tread and landing):
   the block grid is rebuilt procedurally on the torus (running bond or square
   grid, whole studs). Each block FACE is a transplant: a window cut from the
   interior of one painted block of the swatch (joints detected automatically,
   window kept clear of the swatch's joints and rims), stretched onto the block.
   The bevel, the rim light and the joints are procedural, coloured from the
   swatch's own joint pixels. Nothing is cross-faded: a block's pixels depend only
   on (block id, position inside the block), both periodic.
2. Ornament (the frieze, the sun disk decal): geometry rebuilt procedurally
   (rails, zigzag struts, rays), shaded through a height field and coloured by
   rank-mapping onto the colour ramp of the swatch's own gold / lapis pixels.
3. Organic surfaces: smooth sandstone (side, riser, frieze background) is the
   swatch upscaled and made periodic by an offset blend on a noisy contour (X then
   Y). Sand ripples, brushed brass and the striped cloth are procedural on the
   torus (integer ripple / stripe / thread counts per tile) and rank-mapped onto
   the swatch's colour ramp.

Colour spaces
- <Name>_color.png is the colour the player should SEE (the concept).
- <Name>_color_studio.png is the map to upload: Studio renders MaterialVariant
  maps darker and about twice as saturated, the darker the map the more it loses
  (docs/reference/decor-direction.md section 3). Grade: luminance (Rec.601)
  L' = L ** STUDIO_GAMMA, then chroma around the luminance scaled by
  (L'/L) * STUDIO_CHROMA, i.e. the relative saturation times STUDIO_CHROMA. With
  gamma 0.55 the mean-luminance lift is x1.34 at L 0.52 to x2.0 at L 0.21, the same
  lift as the zone 1 v2 maps that were uploaded on 2026-12-04 (fitted on those
  files: x1.35 limestone, x1.30 pavement, x1.50 wood, x2.20 slate).

Normal maps: tangent space, OpenGL convention (green = up in the image), as
Roblox expects; flat = (127,127,255).

    python -I make_helion_textures.py            # everything, next to _src
"""

from __future__ import annotations

import json
import math
import sys
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter, map_coordinates

HERE = Path(__file__).resolve().parent
OUT = HERE.parent
REPO = OUT.parents[2]
SHEET_SRC = REPO / "ui" / "concepts" / "zone2" / "10_textures_sheet.png"
SW_DIR = HERE / "swatches"

N = 1024
LUMW = np.array([0.299, 0.587, 0.114])
STUDIO_GAMMA = 0.55
STUDIO_CHROMA = 0.55
FONT = "C:/Windows/Fonts/segoeuib.ttf"

YY, XX = np.mgrid[0:N, 0:N].astype(np.float64)
XX += 0.5
YY += 0.5


# ---------------------------------------------------------------- swatches
SWATCH_NAMES = ["1_sandstone_blocks", "2_frieze", "3_lapis_tiles", "4_smooth_sandstone", "5_pavers",
                "6_sand", "7_cloth", "8_gold", "9_tomb"]
# white gutters measured on the 1254 px sheet (columns / rows of near-white pixels)
SHEET_COLS = [(5, 416), (421, 834), (839, 1249)]
SHEET_ROWS = [(5, 414), (419, 833), (838, 1249)]


def crop_swatches() -> None:
    SW_DIR.mkdir(parents=True, exist_ok=True)
    im = Image.open(SHEET_SRC).convert("RGB")
    k = 0
    for r in SHEET_ROWS:
        for c in SHEET_COLS:
            im.crop((c[0] + 2, r[0] + 2, c[1] - 2, r[1] - 2)).save(SW_DIR / f"{SWATCH_NAMES[k]}.png")
            k += 1


def swatch(name: str) -> np.ndarray:
    return np.asarray(Image.open(SW_DIR / f"{name}.png").convert("RGB")).astype(np.float64) / 255.0


# ---------------------------------------------------------------- helpers
def rgb(r: float, g: float, b: float) -> np.ndarray:
    return np.array([r, g, b], dtype=np.float64) / 255.0


def hexc(h: str) -> np.ndarray:
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float64) / 255.0


def smoothstep(e0: float, e1: float, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def lum(c: np.ndarray) -> np.ndarray:
    return c @ LUMW


def studio_grade(c: np.ndarray) -> np.ndarray:
    """Lighter and less saturated, more lift for darker texels (see module doc)."""
    L = np.maximum(lum(c), 1e-4)[..., None]
    L2 = L ** STUDIO_GAMMA
    out = L2 + (c - L) * (L2 / L) * STUDIO_CHROMA
    return np.clip(out, 0.0, 1.0)


def vnoise(rng, kx: int, ky: int, n: int = N) -> np.ndarray:
    """Value noise, kx x ky lattice cells over the tile, wrapped: exact period n."""
    g = rng.random((ky, kx)) * 2.0 - 1.0
    fx = np.arange(n) * kx / n
    fy = np.arange(n) * ky / n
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


def fbm(rng, kx: int, ky: int, octaves: int = 4, gain: float = 0.5) -> np.ndarray:
    out = np.zeros((N, N))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        out += amp * vnoise(rng, kx * 2 ** o, ky * 2 ** o)
        tot += amp
        amp *= gain
    return out / tot


def pnoise(rng, feature_px: float, octaves: int = 3, aniso=(1.0, 1.0)) -> np.ndarray:
    """Tileable FFT-filtered noise, zero mean, unit std (after tex_tools.pnoise)."""
    out = np.zeros((N, N))
    amp, tot = 1.0, 0.0
    fy = np.fft.fftfreq(N)[:, None] * aniso[1]
    fx = np.fft.fftfreq(N)[None, :] * aniso[0]
    r = np.sqrt(fx ** 2 + fy ** 2)
    for o in range(octaves):
        filt = np.exp(-0.5 * (r / ((2 ** o) / feature_px)) ** 2)
        n = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * filt))
        out += amp * n / (n.std() + 1e-9)
        tot += amp
        amp *= 0.5
    out /= tot
    return (out - out.mean()) / (out.std() + 1e-9)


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
        sub = self.a[y0 + p: y1 + p, x0 + p: x1 + p]
        np.maximum(sub, m * value, out=sub)

    def fold(self) -> np.ndarray:
        p, a = self.p, self.a
        core = a[p: p + N, p: p + N].copy()
        core[:p, :] = np.maximum(core[:p, :], a[p + N:, p: p + N])
        core[-p:, :] = np.maximum(core[-p:, :], a[:p, p: p + N])
        core[:, :p] = np.maximum(core[:, :p], a[p: p + N, p + N:])
        core[:, -p:] = np.maximum(core[:, -p:], a[p: p + N, :p])
        core[:p, :p] = np.maximum(core[:p, :p], a[p + N:, p + N:])
        core[:p, -p:] = np.maximum(core[:p, -p:], a[p + N:, :p])
        core[-p:, :p] = np.maximum(core[-p:, :p], a[:p, p + N:])
        core[-p:, -p:] = np.maximum(core[-p:, -p:], a[:p, :p])
        return core


def speckles(rng, count: int, rmin: float, rmax: float) -> np.ndarray:
    s = Stamps()
    for _ in range(count):
        s.disk(rng.uniform(0, N), rng.uniform(0, N), rng.uniform(rmin, rmax), 1.0, 0.7)
    return s.fold()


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


PAINT_LIGHT = np.array([-0.55, 0.65, 1.0]) / np.linalg.norm([-0.55, 0.65, 1.0])  # top-left, as the swatches


def painted_shade(n: np.ndarray) -> np.ndarray:
    return n @ PAINT_LIGHT - PAINT_LIGHT[2]


def colour_ramp(pixels: np.ndarray, bins: int = 256) -> np.ndarray:
    """Colours of a swatch region sorted by luminance: ramp[q] = typical colour at quantile q."""
    px = pixels.reshape(-1, 3)
    order = np.argsort(lum(px), kind="stable")
    px = px[order]
    edges = np.linspace(0, len(px), bins + 1).astype(int)
    ramp = np.array([np.median(px[edges[i]:max(edges[i + 1], edges[i] + 1)], 0) for i in range(bins)])
    # light smoothing along the ramp so neighbouring quantiles do not jump in hue
    k = np.array([1, 2, 3, 2, 1], float)
    k /= k.sum()
    padded = np.vstack([ramp[:1].repeat(2, 0), ramp, ramp[-1:].repeat(2, 0)])
    return np.stack([np.convolve(padded[:, c], k, mode="valid") for c in range(3)], -1)


def rank_map(field_: np.ndarray, ramp: np.ndarray, lo: float = 0.0, hi: float = 1.0) -> np.ndarray:
    """Rank-transform a field to [lo, hi] quantiles and read the colour ramp there."""
    flat = field_.ravel()
    q = np.empty(flat.size)
    q[np.argsort(flat, kind="stable")] = np.linspace(0, 1, flat.size)
    q = lo + (hi - lo) * q
    pos = q * (len(ramp) - 1)
    i0 = np.floor(pos).astype(int)
    i1 = np.minimum(i0 + 1, len(ramp) - 1)
    t = (pos - i0)[:, None]
    return (ramp[i0] * (1 - t) + ramp[i1] * t).reshape(field_.shape + (3,))


def recolour(img: np.ndarray, src_mean: np.ndarray, dst_mean: np.ndarray) -> np.ndarray:
    return np.clip(img * (dst_mean / np.maximum(src_mean, 1e-4)), 0, 1)


# ---------------------------------------------------------------- layouts
@dataclass
class Block:
    x0: float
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
    blocks: list
    idx: list = field(default_factory=list)

    def __post_init__(self) -> None:
        flat = self.bid.ravel()
        order = np.argsort(flat, kind="stable")
        counts = np.bincount(flat, minlength=len(self.blocks))
        self.idx = np.split(order, np.cumsum(counts)[:-1])


def layout_running_bond(bw: int, bh: int) -> Layout:
    nrows, ncols = N // bh, N // bw
    assert nrows % 2 == 0 and N % bw == 0 and N % bh == 0
    row = (YY // bh).astype(int)
    off = (row % 2) * (bw / 2)
    xs = (XX - off) % N
    col = (xs // bw).astype(int)
    lu = xs - col * bw
    lv = YY - row * bh
    bid = row * ncols + col
    blocks = [Block(c * bw + (r % 2) * bw / 2, r * bh, bw, bh) for r in range(nrows) for c in range(ncols)]
    return Layout(bid, lu, lv, np.full((N, N), float(bw)), np.full((N, N), float(bh)), blocks)


def layout_grid(s: int) -> Layout:
    n = N // s
    assert N % s == 0
    col = (XX // s).astype(int)
    row = (YY // s).astype(int)
    blocks = [Block(c * s, r * s, s, s) for r in range(n) for c in range(n)]
    return Layout(row * n + col, XX - col * s, YY - row * s, np.full((N, N), float(s)), np.full((N, N), float(s)), blocks)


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


# ---------------------------------------------------------------- swatch block detection
def _peaks(p: np.ndarray, th: float) -> list:
    idx = np.where(p > th)[0]
    groups, cur = [], []
    for i in idx:
        if cur and i - cur[-1] > 3:
            groups.append(cur)
            cur = []
        cur.append(i)
    if cur:
        groups.append(cur)
    return [float(np.average(g, weights=p[g])) + 0.5 for g in groups]


def detect_cells(sw: np.ndarray, light_joint: bool, inset: float, dark_thr: float = 0.10) -> list:
    """Block faces of a swatch: rectangles between the detected joint centre lines,
    inset by `inset` px on a joint side (joint + painted rim) and 2 px on a swatch edge."""
    L = lum(sw)
    med = np.median(L)
    j = (L > med + 0.12) if light_joint else (L < med - dark_thr)
    H, W = L.shape
    hj = _peaks(j.mean(1), 0.5)
    ys = [(0.0, False)] + [(y, True) for y in hj] + [(float(H), False)]
    cells = []
    for k in range(len(ys) - 1):
        (y0, jy0), (y1, jy1) = ys[k], ys[k + 1]
        if y1 - y0 < 30:
            continue
        band = j[int(y0) + 6: int(y1) - 6]
        vj = _peaks(band.mean(0), 0.5)
        xs = [(0.0, False)] + [(x, True) for x in vj] + [(float(W), False)]
        for m in range(len(xs) - 1):
            (x0, jx0), (x1, jx1) = xs[m], xs[m + 1]
            cx0 = x0 + (inset if jx0 else 2)
            cx1 = x1 - (inset if jx1 else 2)
            cy0 = y0 + (inset if jy0 else 2)
            cy1 = y1 - (inset if jy1 else 2)
            if cx1 - cx0 > 20 and cy1 - cy0 > 20:
                cells.append((cx0, cy0, cx1, cy1))
    return cells


def transplant(lay: Layout, sw: np.ndarray, cells: list, rng, sub=(0.82, 0.97), flip=True) -> tuple:
    """Each block's face = a window from one swatch face, stretched onto the block.
    Neighbouring blocks (toroidal distance) never share a source face when avoidable."""
    ws = np.array([c[2] - c[0] for c in cells])
    hs = np.array([c[3] - c[1] for c in cells])
    keep = [i for i in range(len(cells)) if ws[i] >= 0.5 * ws.max() and hs[i] >= 0.7 * hs.max()]
    cells = [cells[i] for i in keep]
    nb = len(lay.blocks)
    cen = np.array([((b.x0 + b.w / 2) % N, (b.y0 + b.h / 2) % N) for b in lay.blocks])
    reach = 1.6 * max(lay.blocks[0].w, lay.blocks[0].h)
    assign = -np.ones(nb, int)
    used = np.zeros(len(cells), int)
    for k in rng.permutation(nb):
        d = np.abs(cen - cen[k])
        d = np.minimum(d, N - d)
        near = (np.hypot(d[:, 0], d[:, 1]) < reach) & (assign >= 0)
        banned = set(assign[near].tolist())
        cand = [i for i in range(len(cells)) if i not in banned] or list(range(len(cells)))
        mu = min(used[i] for i in cand)
        cand = [i for i in cand if used[i] == mu]
        assign[k] = cand[int(rng.integers(0, len(cand)))]
        used[assign[k]] += 1
    wx0 = np.zeros(nb)
    wy0 = np.zeros(nb)
    ww = np.zeros(nb)
    wh = np.zeros(nb)
    fl = np.zeros(nb, bool)
    for k, b in enumerate(lay.blocks):
        cx0, cy0, cx1, cy1 = cells[assign[k]]
        cw, ch = cx1 - cx0, cy1 - cy0
        aspect = b.w / b.h
        h_ = ch * rng.uniform(*sub)
        w_ = min(cw * rng.uniform(0.9, 1.0), h_ * aspect * rng.uniform(0.9, 1.12))
        h_ = min(h_, w_ / aspect * 1.15)
        wx0[k] = cx0 + rng.uniform(0, cw - w_)
        wy0[k] = cy0 + rng.uniform(0, ch - h_)
        ww[k], wh[k] = w_, h_
        fl[k] = flip and rng.random() < 0.5
    k = lay.bid
    u = lay.lu / lay.bw
    v = lay.lv / lay.bh
    u = np.where(fl[k], 1 - u, u)
    sx = wx0[k] + u * ww[k] - 0.5
    sy = wy0[k] + v * wh[k] - 0.5
    out = np.dstack([map_coordinates(sw[..., c], [sy, sx], order=3, mode="nearest") for c in range(3)])
    return np.clip(out, 0, 1), {"source_faces": len(cells), "uses_per_face": used.tolist()}


# ---------------------------------------------------------------- results
@dataclass
class Result:
    color: np.ndarray
    normal: np.ndarray | None
    rough: np.ndarray
    notes: dict
    metal: np.ndarray | None = None


@dataclass
class BlockSpec:
    swatch: str
    layout: str  # "bond" or "grid"
    bw: int
    bh: int
    joint: float
    radius: float
    bevel: float
    inset: float
    joint_col: tuple
    joint_core: tuple
    light_joint: bool = False
    shade: float = 0.45
    bevel_h: float = 8.0
    detail_h: float = 2.5
    ao_w: float = 6.0
    ao_k: float = 0.10
    tint_jit: float = 0.03
    value_jit: float = 0.03
    face_mean: tuple | None = None  # recolour the faces to this on-screen mean
    rough_face: float = 0.85
    rough_joint: float = 0.95
    wobble: float = 1.2
    pores: int = 300
    pore_k: float = 0.07
    face_norm: float = 0.0  # 0 keeps the swatch's block-to-block variation, 1 flattens it
    seed: int = 1


def make_blocks(spec: BlockSpec) -> Result:
    rng = np.random.default_rng(spec.seed)
    sw = swatch(spec.swatch)
    cells = detect_cells(sw, spec.light_joint, spec.inset)
    lay = layout_running_bond(spec.bw, spec.bh) if spec.layout == "bond" else layout_grid(spec.bw)
    face, tnotes = transplant(lay, sw, cells, rng)
    nb = len(lay.blocks)
    if spec.face_norm > 0:
        flat = face.reshape(-1, 3)
        gm = flat.mean(0)
        for ids in lay.idx:
            m = flat[ids].mean(0)
            flat[ids] *= 1.0 + spec.face_norm * (gm / m - 1.0)
    # per block: a small value and warm/cool step
    val = 1.0 + rng.uniform(-spec.value_jit, spec.value_jit, nb)
    tw = rng.uniform(-1, 1, nb)
    tint = np.stack([1 + spec.tint_jit * tw, np.ones(nb), 1 - spec.tint_jit * tw], -1) * val[:, None]
    face = face * tint[lay.bid]
    if spec.face_mean is not None:
        fm = np.median(face.reshape(-1, 3), 0)
        face = recolour(face, fm, rgb(*spec.face_mean))
    # geometry: rounded-rect face, bevel down into the joint
    wob = fbm(rng, 16, 16, 3) * spec.wobble
    depth = face_depth(lay, spec.joint, spec.radius, wob)
    t = np.clip(depth / spec.bevel, 0, 1)
    hb = (1 - (1 - t) ** 2) * spec.bevel_h
    fl = gaussian_filter(lum(face), 0.8, mode="wrap")
    hp = (fl - gaussian_filter(fl, 6.0, mode="wrap")) * (depth > 0)
    hpx = gaussian_filter(hb, 0.8, mode="wrap") + spec.detail_h * hp / (np.abs(hp).std() * 4 + 1e-6)
    nb_only = height_to_normal(gaussian_filter(hb, 0.8, mode="wrap"))
    n = height_to_normal(hpx)
    img = face * (1.0 + spec.shade * painted_shade(nb_only))[..., None]
    if spec.pores:
        img *= (1.0 - spec.pore_k * speckles(rng, spec.pores, 1.0, 2.2))[..., None]
    # joints (colours from the swatch's own joint pixels)
    face_a = np.clip(depth + 0.5, 0.0, 1.0)[..., None]
    ao = (1.0 - smoothstep(0.0, spec.ao_w, depth)) * (depth > -0.5)
    img = img * (1.0 - spec.ao_k * ao[..., None])
    core = smoothstep(0.0, 1.0, np.clip(-depth / max(spec.joint / 2 - 0.5, 1.0), 0, 1))[..., None]
    jc = rgb(*spec.joint_col) * (1 - core) + rgb(*spec.joint_core) * core
    jc = jc * (1.0 + 0.04 * fbm(rng, 64, 64, 2)[..., None])
    out = jc * (1 - face_a) + img * face_a
    rough = spec.rough_face * face_a[..., 0] + spec.rough_joint * (1 - face_a[..., 0])
    rough = rough + 0.03 * fbm(rng, 16, 16, 3)
    notes = {
        "layout": f"{spec.layout}, blocks {spec.bw} x {spec.bh} px",
        "joint_px": spec.joint, "bevel_px": spec.bevel, "corner_radius_px": spec.radius,
        "faces": f"transplanted from {tnotes['source_faces']} painted faces of swatch {spec.swatch} "
                 f"(uses per face {tnotes['uses_per_face']}), random window, random mirror",
        "joint_colours": {"edge": list(spec.joint_col), "core": list(spec.joint_core)},
    }
    return Result(np.clip(out, 0, 1), n, np.clip(rough, 0, 1), notes)


# ---------------------------------------------------------------- organic: swatch made periodic
def periodic_from_swatch(sw: np.ndarray, rng, soft: float = 18.0) -> np.ndarray:
    """Upscale to N and make periodic: offset blend along a noisy contour, X then Y.
    Only for organic surfaces (no structure that could ghost)."""
    img = np.asarray(Image.fromarray((np.clip(sw, 0, 1) * 255 + 0.5).astype(np.uint8)).resize((N, N), Image.LANCZOS)).astype(np.float64) / 255.0

    def mask(coord: np.ndarray, wobble: np.ndarray) -> np.ndarray:
        d = np.abs(coord - N / 2)  # 0 at the centre line, N/2 on the tile edge
        thr = N / 4 + wobble
        return 1.0 - smoothstep(thr - soft, thr + soft, d)

    # X: B = A shifted by half a tile; take A around the centre column, B near the edges
    wy = fbm(rng, 4, 8, 3)[:, :1] * 70  # depends on y only
    wx = mask(XX, wy)
    a = img
    b = np.roll(img, N // 2, axis=1)
    c = a * wx[..., None] + b * (1 - wx[..., None])
    # Y: the same with a contour periodic in x (keeps the X result periodic)
    wobx = fbm(rng, 8, 4, 3)[:1, :] * 70  # depends on x only, periodic
    wy2 = mask(YY, wobx)
    d = np.roll(c, N // 2, axis=0)
    return c * wy2[..., None] + d * (1 - wy2[..., None])


def make_smooth_sandstone(target: tuple, seed: int, mirror: bool, grain: float, note: str) -> Result:
    rng = np.random.default_rng(seed)
    sw = swatch("4_smooth_sandstone")
    if mirror:
        sw = sw[:, ::-1]
    img = periodic_from_swatch(sw, rng)
    img = recolour(img, np.median(img.reshape(-1, 3), 0), rgb(*target))
    # crisp fine grain at full resolution (the swatch detail is 2.5x upscaled)
    img *= (1.0 + grain * pnoise(rng, 1.2, 2))[..., None]
    img *= (1.0 - 0.06 * speckles(rng, 500, 0.9, 1.8) + 0.04 * speckles(rng, 300, 0.8, 1.5))[..., None]
    L = gaussian_filter(lum(img), 1.0, mode="wrap")
    h = (L - gaussian_filter(L, 10, mode="wrap")) / 0.02 * 1.4
    n = height_to_normal(h)
    rough = 0.86 + 0.04 * fbm(rng, 16, 16, 3)
    return Result(np.clip(img, 0, 1), n, rough, {"method": note})


# ---------------------------------------------------------------- sand ripples
def make_sand(seed: int = 6) -> Result:
    rng = np.random.default_rng(seed)
    sw = swatch("6_sand")
    ramp = colour_ramp(gaussian_filter(sw, (1.2, 1.2, 0)))
    k = 5  # ripples per tile along the image Y
    # sinuous crest lines: the warp varies mostly along X (lines bend), little along Y
    warp = fbm(rng, 2, 1, 2) * 1.5 + fbm(rng, 4, 2, 2) * 0.10
    phase = k * (YY / N) + warp
    f = phase - np.floor(phase)
    # asymmetric ripple: long gentle windward slope, short steep lee side after the crest
    CR = 0.80
    # sharp crest, rounded trough: (t)^1.5 up the windward side, (1-t)^1.5 down the lee
    up = (np.clip(f / CR, 0, 1)) ** 1.5
    down = (1.0 - np.clip((f - CR) / (1.0 - CR), 0, 1)) ** 1.5
    h = np.where(f < CR, up, down)
    h = gaussian_filter(h, 1.0, mode="wrap")
    hpx = h * 34.0 + fbm(rng, 32, 32, 2) * 0.4
    crest = np.exp(-((f - (CR - 0.035)) / 0.03) ** 2)  # thin bright line just before each crest
    n = height_to_normal(hpx)
    light = np.array([-0.2, 0.9, 0.55])
    light /= np.linalg.norm(light)
    shade = n @ light + 0.012 * fbm(rng, 8, 8, 3) + 0.05 * crest
    img = rank_map(shade, ramp, 0.02, 0.98)
    img *= (1.0 + 0.03 * fbm(rng, 4, 4, 3))[..., None]  # broad soft drifts
    img *= (1.0 + 0.012 * pnoise(rng, 0.9, 1))[..., None]
    img *= (1.0 + 0.12 * speckles(rng, 1500, 0.6, 1.1) - 0.06 * speckles(rng, 900, 0.6, 1.0))[..., None]
    rough = 0.95 - 0.04 * speckles(rng, 800, 0.5, 0.9)
    return Result(np.clip(img, 0, 1), n, np.clip(rough, 0, 1),
                  {"method": f"procedural ripples ({k} per tile, asymmetric profile, periodic warp), "
                             "lit from the top-left and rank-mapped onto the colour ramp of swatch 6; glitter speckles"})


# ---------------------------------------------------------------- brushed brass
def make_gold(seed: int = 8) -> Result:
    rng = np.random.default_rng(seed)
    sw = swatch("8_gold")
    plate = sw[45:360, 4:-4]  # the brushed plate between the swatch's rails
    ramp = colour_ramp(gaussian_filter(plate, (0.6, 0.6, 0)))
    # streaks long along X: frequency cut-off ~1/200 px along X, ~1/1.5 px across
    fine = pnoise(rng, 1.5, 3, aniso=(130.0, 1.0))
    mid = pnoise(rng, 4.0, 2, aniso=(45.0, 1.0))
    broad = fbm(rng, 2, 3, 3)  # soft sheen patches
    broad = broad / (broad.std() + 1e-9)
    s = 0.36 * fine + 0.44 * mid + 0.40 * broad
    img = rank_map(s, ramp, 0.08, 0.93)
    h = 0.5 * fine + 0.3 * mid
    n = height_to_normal(h * 0.6)
    rough = np.clip(0.38 + 0.06 * fine / 3, 0, 1)
    metal = np.ones((N, N))
    return Result(np.clip(img, 0, 1), n, rough,
                  {"method": "procedural brushed streaks (FFT noise stretched along X) + broad soft sheen, "
                             "rank-mapped onto the colour ramp of swatch 8's plate. The swatch's two border rails are "
                             "left out: a trim material must read the same at any part size."}, metal)


# ---------------------------------------------------------------- striped cloth
def make_cloth(seed: int = 7) -> Result:
    rng = np.random.default_rng(seed)
    sw = swatch("7_cloth").reshape(-1, 3)
    sand_px = sw[sw[:, 0] > sw[:, 2] + 0.2]
    navy_px = sw[sw[:, 2] > sw[:, 0] + 0.15]
    sand_ramp = colour_ramp(sand_px)
    navy_l = lum(navy_px)
    teal = hexc("#1F7A78")
    teal_ramp = np.array([teal * (l / np.median(navy_l)) for l in np.quantile(navy_l, np.linspace(0, 1, 256))])
    periods = 4
    p = N / periods
    edge_wob = fbm(rng, 4, 24, 2) * 2.0  # painted stripe edges, +-2 px
    x = (XX + edge_wob) % p
    stripe = smoothstep(-0.8, 0.8, x - p * 0.02) * (1 - smoothstep(-0.8, 0.8, x - p * 0.52))  # 1 on the teal stripe
    # plain weave, 8 px threads (128 threads per tile)
    tp = 8.0
    cx = np.floor(XX / tp)
    cy = np.floor(YY / tp)
    warp_on_top = ((cx + cy) % 2) == 0
    fx = (XX % tp) / tp
    fy = (YY % tp) / tp
    warp_prof = np.sin(np.pi * fx) ** 0.8
    weft_prof = np.sin(np.pi * fy) ** 0.8
    weave = np.where(warp_on_top, warp_prof * (0.7 + 0.3 * np.cos(np.pi * (fy - 0.5)) ** 2),
                     weft_prof * (0.7 + 0.3 * np.cos(np.pi * (fx - 0.5)) ** 2))
    mottle = fbm(rng, 4, 4, 4)
    q = 0.5 + 0.9 * mottle + 0.08 * pnoise(rng, 3.0, 2)
    q = (q - q.min()) / (q.max() - q.min())
    base_sand = rank_map(q, sand_ramp, 0.15, 0.85)
    base_teal = rank_map(q, teal_ramp, 0.15, 0.85)
    img = base_sand * (1 - stripe[..., None]) + base_teal * stripe[..., None]
    img *= (0.90 + 0.14 * weave)[..., None]
    hpx = weave * 1.6 + 0.4 * mottle
    n = height_to_normal(hpx)
    rough = 0.93 + 0.03 * weave
    return Result(np.clip(img, 0, 1), n, np.clip(rough, 0, 1),
                  {"method": f"procedural: {periods} stripe periods per tile (teal 50 %), painted edges, "
                             f"plain weave of {int(N / tp)} threads per tile, soft mottling; sand from swatch 7's ramp, "
                             "navy stripes recoloured to lapis-teal #1F7A78 keeping their value variation"})


# ---------------------------------------------------------------- frieze
def gold_ramp_from_frieze() -> np.ndarray:
    sw = swatch("2_frieze")
    px = sw[110:295].reshape(-1, 3)
    m = (px[:, 0] > 0.6) & (px[:, 0] - px[:, 2] > 0.45) & (px[:, 1] > 0.35)
    return colour_ramp(px[m])


def lapis_ramp() -> np.ndarray:
    sw = swatch("3_lapis_tiles")
    cells = detect_cells(sw, True, 6)
    px = np.concatenate([sw[int(c[1]):int(c[3]), int(c[0]):int(c[2])].reshape(-1, 3) for c in cells])
    px = recolour(px, np.median(px, 0), hexc("#1F7A78"))
    return colour_ramp(px)


def make_frieze(seed: int = 2) -> Result:
    rng = np.random.default_rng(seed)
    # layout, px rows (SPT 8 -> 128 px per stud)
    RT0, RT1 = 300, 380  # top rail
    BT0, BT1 = 644, 724  # bottom rail
    L0, L1 = RT1, BT0  # lapis band
    periods = 3
    P = N / periods
    strut_w = 30.0
    # background sandstone (organic, periodic), recoloured to the frieze swatch's sandstone
    bg = make_smooth_sandstone((229, 157, 84), seed + 40, False, 0.015, "").color
    # height field
    y = YY
    rail_t = np.clip(np.minimum(y - RT0, RT1 - y) / 10.0, 0, 1)
    rail_b = np.clip(np.minimum(y - BT0, BT1 - y) / 10.0, 0, 1)
    rail = np.maximum((y >= RT0) & (y <= RT1), (y >= BT0) & (y <= BT1)).astype(float)
    rail_h = np.maximum(rail_t, rail_b)
    rail_h = np.sqrt(1 - (1 - rail_h) ** 2)
    # zigzag centre line: apex at the top of the band at x = 0, P, 2P; bottom at P/2...
    band_h = L1 - L0
    xp = (XX % P) / P  # 0..1
    zz = L0 + band_h * (1 - np.abs(2 * xp - 1))  # y of the zigzag line at this x (top at xp 0/1, bottom at 0.5)
    slope = 2 * band_h / P
    dist = np.abs(y - zz) / math.sqrt(1 + slope ** 2)
    strut = (1 - smoothstep(strut_w / 2 - 1.0, strut_w / 2 + 1.0, dist)) * ((y > L0 - 2) & (y < L1 + 2))
    strut_prof = np.clip((strut_w / 2 - dist) / 8.0, 0, 1)
    strut_prof = np.sqrt(1 - (1 - strut_prof) ** 2) * strut
    in_band = ((y >= RT0) & (y <= BT1)).astype(float)
    sand_edge = np.minimum(np.abs(y - RT0), np.abs(y - BT1))
    sand_h = 14.0 + 6.0 * np.clip(sand_edge / 10.0, 0, 1)  # sandstone stands proud, bevelled down to the band
    h = np.where(in_band > 0, 0.0, sand_h)
    h = np.where((y > L0) & (y < L1), 2.0, h)  # lapis, recessed
    h = np.maximum(h, rail * (6.0 + 6.0 * rail_h))
    h = np.maximum(h, 5.0 + 6.0 * strut_prof)
    hpx = gaussian_filter(h, 1.0, mode="wrap")
    n = height_to_normal(hpx)
    sh = painted_shade(n)
    # gold: shaded value + brushed streaks, rank-mapped on the gold ramp of the swatch
    gramp = gold_ramp_from_frieze()
    streak = pnoise(rng, 1.5, 2, aniso=(110.0, 1.0))
    gold_val = 0.55 + 1.8 * sh + 0.05 * streak
    gold_mask = np.maximum(rail, (strut_prof > 0).astype(float))
    gm = gold_mask > 0
    gold = np.zeros((N, N, 3))
    vals = gold_val[gm]
    gq = np.clip((vals - np.percentile(vals, 1)) / (np.percentile(vals, 99) - np.percentile(vals, 1)), 0, 1)
    pos = gq * (len(gramp) - 1)
    gold[gm] = gramp[np.round(pos).astype(int)]
    # lapis: painted patches (posterised periodic noise), teal ramp from the lapis tiles swatch
    lr = lapis_ramp()
    patches = fbm(rng, 10, 10, 4)
    pq = np.round(patches * 6) / 6
    pq = gaussian_filter(pq, 1.5, mode="wrap") + 0.15 * patches
    lapis = rank_map(pq, lr, 0.08, 0.92)
    # compose
    img = bg.copy()
    band_a = smoothstep(-0.7, 0.7, np.minimum(y - RT0, BT1 - y))[..., None]
    img = img * (1 - band_a) + lapis * band_a
    # dark contact line under the sandstone lip and around the gold
    ga = np.clip(gold_mask * 1.0, 0, 1)
    ga = gaussian_filter(ga, 0.6, mode="wrap")[..., None]
    img = img * (1.0 + 0.35 * sh[..., None] * (1 - ga))  # sandstone bevel and lapis recess shading
    contact = np.exp(-np.minimum(np.abs(y - RT0), np.abs(y - BT1)) / 3.0) * 0.35
    img = img * (1 - contact[..., None])
    img = img * (1 - ga) + gold * ga
    edge_dark = np.clip(gaussian_filter(gold_mask, 1.2, mode="wrap") - gold_mask, 0, 1)
    img *= (1 - 0.6 * edge_dark)[..., None]
    rough = np.where(gold_mask > 0, 0.42, np.where(in_band > 0, 0.75, 0.86))
    notes = {
        "method": "procedural geometry (rails, zigzag struts, recessed lapis band, proud sandstone lip), "
                  "gold rank-mapped on swatch 2's gold ramp, lapis painted patches on the lapis tiles' teal ramp "
                  "(#1F7A78, the palette's frieze colour, instead of the swatch's bluer lapis), sandstone = organic "
                  "periodic sandstone recoloured to swatch 2's (229,157,84)",
        "rows_px": {"top_rail": [RT0, RT1], "lapis_band": [L0, L1], "bottom_rail": [BT0, BT1]},
        "rows_studs_at_spt_8": {"top_rail": [RT0 / 128, RT1 / 128], "lapis_band": [L0 / 128, L1 / 128],
                                "bottom_rail": [BT0 / 128, BT1 / 128]},
        "zigzag": f"{periods} triangles per tile ({8 / periods:.3f} studs at SPT 8), struts {strut_w:.0f} px",
    }
    return Result(np.clip(img, 0, 1), n, rough, notes)


# ---------------------------------------------------------------- sun disk decal
def make_sundisk(ss: int = 2) -> tuple:
    """1024 px RGBA: golden sun disk, 8 long + 8 short rays, embossed. Not tiling (a decal)."""
    M = N * ss
    yy, xx = np.mgrid[0:M, 0:M].astype(np.float64)
    c = M / 2
    dx, dy = (xx + 0.5 - c) / ss, (yy + 0.5 - c) / ss  # in output px
    r = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)
    R_DISK = 205.0
    R_RING_IN = 150.0
    R_LONG, R_SHORT = 488.0, 372.0
    nr = 16
    a = (ang + math.pi / 2) % (2 * math.pi / nr)
    a = np.minimum(a, 2 * math.pi / nr - a)  # angular distance to the nearest ray axis
    k = np.round(((ang + math.pi / 2) % (2 * math.pi)) / (2 * math.pi / nr)).astype(int) % nr
    tip = np.where(k % 2 == 0, R_LONG, R_SHORT)
    half_w0 = np.where(k % 2 == 0, 62.0, 46.0)  # half width at the disk edge
    # straight-sided triangular ray: half width shrinks linearly to 0 at the tip
    t = np.clip((r - R_DISK + 30) / (tip - R_DISK + 30), 0, 1)
    perp = r * np.sin(a)
    halfw = half_w0 * (1 - t)
    ray_sd = np.minimum(halfw - perp, tip - r)  # >0 inside the ray
    disk_sd = R_DISK - r
    gap = 14.0  # a thin groove between the disk and the rays
    ray_sd = np.minimum(ray_sd, r - (R_DISK + gap))
    shape_sd = np.maximum(disk_sd, ray_sd)
    alpha = np.clip(shape_sd + 0.5, 0, 1)
    # height: disk dome + ring groove + ray ridge
    dome = np.clip(disk_sd / 40.0, 0, 1)
    dome = np.sqrt(1 - (1 - dome) ** 2) * 14 + np.clip(disk_sd / R_DISK, 0, 1) * 10
    groove = np.exp(-((r - R_RING_IN) / 7.0) ** 2) * 6
    ridge = np.clip(ray_sd / np.maximum(halfw, 1) , 0, 1)
    ridge = np.sqrt(np.clip(ridge, 0, 1)) * 14
    h = np.where(disk_sd > 0, dome - groove, np.where(ray_sd > 0, ridge, 0))
    h = gaussian_filter(h, 1.2 * ss)
    dxh = np.gradient(h, axis=1) * ss
    dyh = np.gradient(h, axis=0) * ss
    n = np.dstack([-dxh, dyh, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    sh = n @ PAINT_LIGHT - PAINT_LIGHT[2]
    gramp = gold_ramp_from_frieze()
    v = 0.58 + 1.6 * sh + 0.10 * np.clip(disk_sd / R_DISK, 0, 1)
    v = np.clip(v, 0, 1)
    col = gramp[np.round(v * (len(gramp) - 1)).astype(int)]
    # warm bright centre (#FFD45A palette "or vif") and a dark outline for the cream landing
    centre = np.clip(1 - r / (R_RING_IN - 10), 0, 1) ** 1.5
    col = col * (1 - 0.35 * centre[..., None]) + hexc("#FFD45A") * 0.35 * centre[..., None]
    outline = np.clip(1 - np.abs(shape_sd) / 4.0, 0, 1) * (shape_sd < 4)
    col = col * (1 - 0.45 * outline[..., None]) + rgb(120, 70, 20) * 0.45 * outline[..., None]
    rgba = np.dstack([col, alpha])
    img = Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").resize((N, N), Image.LANCZOS)
    arr = np.asarray(img).astype(np.float64) / 255
    studio = arr.copy()
    studio[..., :3] = studio_grade(arr[..., :3])
    return arr, studio


# ---------------------------------------------------------------- materials
SPECS = {
    "SandstoneBlockHelion": BlockSpec(
        "1_sandstone_blocks", "bond", 256, 128, joint=8, radius=6, bevel=9, inset=8,
        joint_col=(189, 120, 59), joint_core=(150, 89, 40), shade=0.45, bevel_h=8, seed=11),
    "TombStoneHelion": BlockSpec(
        "9_tomb", "bond", 256, 128, joint=10, radius=8, bevel=11, inset=9,
        joint_col=(70, 56, 49), joint_core=(47, 37, 32), shade=0.55, bevel_h=10, ao_k=0.14,
        tint_jit=0.02, pores=250, pore_k=0.06, rough_face=0.9, seed=19),
    "PaverSandHelion": BlockSpec(
        "5_pavers", "grid", 256, 256, joint=6, radius=10, bevel=10, inset=7,
        joint_col=(178, 111, 50), joint_core=(156, 92, 36), shade=0.40, bevel_h=8, face_norm=0.55, seed=15),
    "LapisTileHelion": BlockSpec(
        "3_lapis_tiles", "grid", 128, 128, joint=4, radius=3, bevel=4, inset=6, light_joint=True,
        joint_col=(120, 200, 198), joint_core=(178, 232, 230), shade=0.30, bevel_h=3, detail_h=1.2,
        ao_w=3, ao_k=0.06, tint_jit=0.015, value_jit=0.025, face_mean=(31, 122, 120), pores=120, pore_k=0.05,
        rough_face=0.55, rough_joint=0.85, wobble=0.4, seed=13),
    "HelionStairTread": BlockSpec(
        "3_lapis_tiles", "grid", 256, 256, joint=5, radius=5, bevel=7, inset=6, light_joint=True,
        joint_col=(52, 140, 138), joint_core=(104, 186, 182), shade=0.35, bevel_h=5, detail_h=1.4,
        ao_w=5, ao_k=0.08, tint_jit=0.015, value_jit=0.03, face_mean=(31, 122, 120), pores=160, pore_k=0.05,
        rough_face=0.6, rough_joint=0.85, wobble=0.6, seed=23),
    "HelionStairLanding": BlockSpec(
        "5_pavers", "grid", 256, 256, joint=5, radius=10, bevel=9, inset=7,
        joint_col=(190, 146, 92), joint_core=(160, 116, 66), shade=0.40, bevel_h=7, ao_k=0.07,
        face_mean=(228, 192, 134), face_norm=0.75, value_jit=0.02, tint_jit=0.015, seed=27),
}

# name: (base material, studs per tile, kind, maker)
MATERIALS = {
    "SandstoneBlockHelion": ("Limestone", 16, "blocks 4 x 2 studs, running bond"),
    "SandstoneFriezeHelion": ("Limestone", 8, "frieze band, tiles along X"),
    "LapisTileHelion": ("Slate", 16, "tiles 2 x 2 studs"),
    "SandstoneSideHelion": ("Limestone", 16, "smooth sandstone, organic"),
    "PaverSandHelion": ("Pavement", 16, "pavers 4 x 4 studs"),
    "SandFloorHelion": ("Sand", 16, "sand ripples, 3.2 studs apart"),
    "StripedClothHelion": ("Fabric", 16, "stripes 2 studs, teal / sand"),
    "GoldTrimHelion": ("Metal", 8, "brushed brass, organic"),
    "TombStoneHelion": ("Slate", 16, "blocks 4 x 2 studs, running bond"),
    "HelionStairTread": ("Slate", 16, "lapis tiles 4 x 4 studs"),
    "HelionStairRiser": ("Limestone", 8, "light smooth sandstone, organic"),
    "HelionStairLanding": ("Pavement", 16, "light sandstone pavers 4 x 4 studs"),
}

SWATCH_OF = {
    "SandstoneBlockHelion": "1_sandstone_blocks", "SandstoneFriezeHelion": "2_frieze", "LapisTileHelion": "3_lapis_tiles",
    "SandstoneSideHelion": "4_smooth_sandstone", "PaverSandHelion": "5_pavers", "SandFloorHelion": "6_sand",
    "StripedClothHelion": "7_cloth", "GoldTrimHelion": "8_gold", "TombStoneHelion": "9_tomb",
    "HelionStairTread": "3_lapis_tiles", "HelionStairRiser": "4_smooth_sandstone", "HelionStairLanding": "5_pavers",
}


def build(name: str) -> Result:
    if name in SPECS:
        return make_blocks(SPECS[name])
    if name == "SandstoneSideHelion":
        return make_smooth_sandstone((217, 180, 122), 4, False, 0.02,
                                     "swatch 4 upscaled x2.5, made periodic by an offset blend on a noisy contour "
                                     "(X then Y), recoloured to #D9B47A, fine grain and speckles added at full res")
    if name == "HelionStairRiser":
        return make_smooth_sandstone((228, 196, 140), 34, True, 0.02,
                                     "swatch 4 mirrored, upscaled x2.5, made periodic by an offset blend on a noisy "
                                     "contour, recoloured lighter than the side (#E4C48C); meant at SPT 8 for finer detail")
    if name == "SandFloorHelion":
        return make_sand()
    if name == "GoldTrimHelion":
        return make_gold()
    if name == "StripedClothHelion":
        return make_cloth()
    if name == "SandstoneFriezeHelion":
        return make_frieze()
    raise KeyError(name)


# ---------------------------------------------------------------- outputs
def u8(a: np.ndarray) -> np.ndarray:
    return np.clip(np.round(a * 255.0), 0, 255).astype(np.uint8)


def seam_metric(a: np.ndarray) -> dict:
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


def font(size: int):
    return ImageFont.truetype(FONT, size)


def write_material(name: str, res: Result) -> dict:
    d = OUT / name
    d.mkdir(parents=True, exist_ok=True)
    col8 = u8(res.color)
    stu8 = u8(studio_grade(res.color))
    files = {}
    Image.fromarray(col8).save(d / f"{name}_color.png", optimize=True)
    Image.fromarray(stu8).save(d / f"{name}_color_studio.png", optimize=True)
    files["color"] = f"{name}/{name}_color.png"
    files["color_studio"] = f"{name}/{name}_color_studio.png"
    seams = {"color": seam_metric(col8), "color_studio": seam_metric(stu8)}
    if res.normal is not None:
        nrm8 = encode_normal(res.normal)
        Image.fromarray(nrm8).save(d / f"{name}_normal.png", optimize=True)
        files["normal"] = f"{name}/{name}_normal.png"
        seams["normal"] = seam_metric(nrm8)
    rgh8 = u8(res.rough)
    Image.fromarray(rgh8, "L").save(d / f"{name}_roughness.png", optimize=True)
    files["roughness"] = f"{name}/{name}_roughness.png"
    if res.metal is not None:
        Image.fromarray(u8(res.metal), "L").save(d / f"{name}_metalness.png", optimize=True)
        files["metalness_optional"] = f"{name}/{name}_metalness.png"
    # 3 x 3 tiling, raw | studio, for eyeballing seams (1536 px each half)
    raw3 = Image.fromarray(np.tile(col8, (3, 3, 1))).resize((1536, 1536), Image.LANCZOS)
    stu3 = Image.fromarray(np.tile(stu8, (3, 3, 1))).resize((1536, 1536), Image.LANCZOS)
    pair = Image.new("RGB", (3072 + 24, 1536), (24, 22, 40))
    pair.paste(raw3, (0, 0))
    pair.paste(stu3, (1536 + 24, 0))
    pair.save(d / f"{name}_tile3x3.png", optimize=True)
    files["tile3x3"] = f"{name}/{name}_tile3x3.png"
    return {"files": files, "seams": seams}


def make_sheet(names: list, decal: tuple, landing_color: np.ndarray) -> None:
    cell = 400
    gap = 10
    pad = 28
    per_row = 3
    label_h = 64
    pair_w = 2 * cell + gap
    rows = math.ceil(len(names) / per_row) + 1
    W = pad + per_row * (pair_w + pad)
    head = 120
    H = head + rows * (cell + label_h + pad) + pad
    sheet = Image.new("RGB", (W, H), (20, 18, 34))
    dr = ImageDraw.Draw(sheet)
    dr.text((pad, 18), "Helion Sands (zone 2) - tiled surface textures, each shown 3 x 3 tiles", font=font(40), fill=(244, 238, 250))
    dr.text((pad, 70), "left: colour map as it should look (the concept)   |   right: _studio map to upload (lighter, less saturated)",
            font=font(24), fill=(196, 190, 214))
    for i, name in enumerate(names):
        rr, cc = divmod(i, per_row)
        x = pad + cc * (pair_w + pad)
        y = head + rr * (cell + label_h + pad)
        d = OUT / name
        col = np.asarray(Image.open(d / f"{name}_color.png"))
        stu = np.asarray(Image.open(d / f"{name}_color_studio.png"))
        sheet.paste(Image.fromarray(np.tile(col, (3, 3, 1))).resize((cell, cell), Image.LANCZOS), (x, y + label_h))
        sheet.paste(Image.fromarray(np.tile(stu, (3, 3, 1))).resize((cell, cell), Image.LANCZOS), (x + cell + gap, y + label_h))
        base, spt, kind = MATERIALS[name]
        dr.text((x, y + 2), name, font=font(26), fill=(244, 238, 250))
        dr.text((x, y + 34), f"{base}, StudsPerTile {spt} - {kind}", font=font(19), fill=(190, 184, 208))
    # decal row: the sun disk on one landing tile, raw and studio
    rr = rows - 1
    y = head + rr * (cell + label_h + pad)
    raw, stu = decal
    for j, (dec, base_tile) in enumerate([(raw, landing_color), (stu, studio_grade(landing_color))]):
        a = dec[..., 3:4]
        comp = base_tile * (1 - a) + dec[..., :3] * a
        x = pad + j * (cell + gap)
        sheet.paste(Image.fromarray(u8(comp)).resize((cell, cell), Image.LANCZOS), (x, y + label_h))
        chk = ((XX // 64 + YY // 64) % 2)[..., None] * 0.15 + 0.6
        comp2 = chk * (1 - a) + dec[..., :3] * a
        sheet.paste(Image.fromarray(u8(comp2)).resize((cell, cell), Image.LANCZOS), (pad + 2 * (cell + gap) + pad + j * (cell + gap), y + label_h))
    dr.text((pad, y + 2), "HelionStairLanding_sundisk (decal, not tiling)", font=font(26), fill=(244, 238, 250))
    dr.text((pad, y + 34), "on one landing tile: raw | studio          on a checker (alpha): raw | studio", font=font(19), fill=(190, 184, 208))
    sheet.save(OUT / "sheet.png", optimize=True)


def main() -> None:
    crop_swatches()
    only = [a for a in sys.argv[1:] if not a.startswith("-")]
    names = list(MATERIALS)
    manifest = {
        "zone": "Helion Sands (zone 2)",
        "generated_by": "assets/textures/helion/_src/make_helion_textures.py",
        "source": "ui/concepts/zone2/10_textures_sheet.png (owner-validated), cropped to _src/swatches/",
        "size_px": N,
        "material_pattern": "Regular (Organic would scramble the tiling and break the joint grid)",
        "normal_map": "tangent space, OpenGL convention (+Y green = up in the image), as Roblox expects; flat = (127,127,255)",
        "roughness_map": "grayscale, black smooth, white rough",
        "studio_grade": {
            "luminance_gamma": STUDIO_GAMMA,
            "relative_saturation_factor": STUDIO_CHROMA,
            "formula": "L = 0.299 R + 0.587 G + 0.114 B; L' = L^0.55; out = L' + (c - L) * (L'/L) * 0.55",
            "why": "Studio renders MaterialVariant maps darker and ~2x as saturated, darker maps lose more "
                   "(decor-direction.md section 3). gamma 0.55 reproduces the luminance lift of the zone 1 v2 maps "
                   "(x1.30 to x2.2); saturation is halved on top. Not yet checked in Studio.",
        },
        "upload": "NOT uploaded (rule 48). Upload the _studio colour maps with the owner's OK.",
        "textures": [],
    }
    results = {}
    for name in names:
        if only and name not in only:
            continue
        res = build(name)
        results[name] = res
        info = write_material(name, res)
        base, spt, kind = MATERIALS[name]
        print(name, info["seams"]["color"])
        manifest["textures"].append({
            "name": name,
            "base_material": base,
            "studs_per_tile": spt,
            "px_per_stud": N // spt,
            "material_pattern": "Regular",
            "swatch": SWATCH_OF[name],
            "kind": kind,
            "files": info["files"],
            "notes": res.notes,
            "seam_check_mean_abs_diff_0_255": info["seams"],
        })
    decal = make_sundisk()
    d = OUT / "HelionStairLanding"
    d.mkdir(parents=True, exist_ok=True)
    Image.fromarray(u8(decal[0]), "RGBA").save(d / "HelionStairLanding_sundisk.png", optimize=True)
    Image.fromarray(u8(decal[1]), "RGBA").save(d / "HelionStairLanding_sundisk_studio.png", optimize=True)
    for t in manifest["textures"]:
        if t["name"] == "HelionStairLanding":
            t["files"]["decal_sundisk"] = "HelionStairLanding/HelionStairLanding_sundisk.png"
            t["files"]["decal_sundisk_studio"] = "HelionStairLanding/HelionStairLanding_sundisk_studio.png"
            t["decal_note"] = ("1024 px RGBA, transparent background: golden sun disk, 8 long + 8 short rays, for a Decal "
                               "on the landing centre (about 6 x 6 studs). Not tiling.")
    if not only:
        landing = np.asarray(Image.open(OUT / "HelionStairLanding" / "HelionStairLanding_color.png")).astype(np.float64) / 255
        make_sheet(names, decal, landing)
        (OUT / "textures.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
        print("wrote", OUT / "textures.json")


if __name__ == "__main__":
    main()
