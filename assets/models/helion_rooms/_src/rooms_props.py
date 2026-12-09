"""rooms_props.py -- zone 2 "Helion Sands" ROOM DRESSING props (docs/design/zone2-helion-sands.md
sections 2, 4 and 5; concepts ui/concepts/zone2/02, 05, 06, 07, 08 and 09_props_sheet).

    blender -b --factory-startup -t 6 -P rooms_props.py            (whole set)
    powershell -File run.ps1                                         (same, below-normal priority)

Same pipeline as assets/models/quais_decor/_src/decor_props.py (copied, never shared): the
whole set is built in ONE Blender process because it shares ONE 1024 atlas (one image
upload): build every mesh, pack every prop's UV islands into one square, bake AO and edges
and paint each prop into its own texels, pre-grade the atlas for the place, render each
prop, export each prop (.fbx, .obj + .mtl, .glb).

Look: chunky chamfered shapes, flat colour areas with painted edges and AO, our own motifs
only (8-ray sun, winged sun, scarab, lapis + gold triangle frieze). Sizes are studs
(1 Blender unit = 1 stud). Blender +Y is every prop's FRONT (Roblox -Z). Every prop here is
a FLOOR prop: origin at the bottom centre of its bounding box, base on z = 0.
"""
import sys, os, math, json, time
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import helion_lib as Q  # noqa: E402
import gam  # noqa: E402
import grade as G  # noqa: E402

KIT = Q.KIT
ATLAS = 1024           # Roblox downsizes images over 1024 on upload: 2048 would buy nothing
ATLAS_RAW = os.path.join(KIT, "atlas", "HelionRooms_atlas.png")
ATLAS_STUDIO = os.path.join(KIT, "atlas", "HelionRooms_atlas_studio.png")
ATLAS_CLASS = os.path.join(KIT, "atlas", "HelionRooms_gradeclass.png")

T = Matrix.Translation


def Rx(d):
    return Matrix.Rotation(math.radians(d), 4, "X")


def Ry(d):
    return Matrix.Rotation(math.radians(d), 4, "Y")


def Rz(d):
    return Matrix.Rotation(math.radians(d), 4, "Z")


def Sc(x=1.0, y=1.0, z=1.0):
    return Matrix.Diagonal((x, y, z, 1.0))


Z2Y = Rx(-90)          # lathe axis +Z -> +Y (toward the front)
Z2X = Ry(90)           # lathe axis +Z -> +X

GOLD_HEX = "#D4A537"
BGOLD_HEX = "#F2C443"
LAPIS_HEX = "#1F7A78"

# ----------------------------------------------------------------- briefs (stage 0)
# dims: the brief's size in studs ('about'), Blender axes (x width, y depth, z height).

BRIEFS = {
    "Chest_Sand": dict(
        what="Dig chest of the Sand Vault (room 99): sits in the sand pit, the reward the player digs out.",
        dims=[3.0, 2.0, 2.2], budget=1000,
        style="sandstone body in blocks with the lapis + gold triangle frieze, lapis domed lid with three gold "
              "bands, gold base and corner bands, gold lock plate with a raised scarab and lapis wings"),
    "Chest_Tomb": dict(
        what="The rarer chest of the Sunken Tomb (room 154): same family, must read rarer at a glance "
             "(Crate_Gold vs Crate_Wood).",
        dims=[3.4, 2.2, 2.6], budget=1200,
        style="lapis going purple, vivid gold everywhere: two-step gold base, wide gold corners and bands, a gold "
              "8-ray sun radiating from the scarab lock, a raised faceted purple gem on the lid, purple gems on "
              "the sides, glints"),
    "Sarcophagus": dict(
        what="Standing sarcophagus in the tomb's niches (room 154).",
        dims=[2.0, 1.5, 6.0], budget=1200,
        style="lapis case with gold bands, striped lapis/gold hood, an ORIGINAL gold mask with serene closed eyes "
              "and a small sun boss on the brow, folded gold arms, a winged scarab on the belly, sandstone plinth "
              "with the frieze"),
    "Scaffold_Wood": dict(
        what="Wooden dig scaffold of the Sand Vault (room 99): a platform tower with a jib, a pulley and a "
             "hanging basket of sand.",
        dims=[8.0, 3.5, 6.0], budget=1600,
        style="graded brown wood posts, beams and X braces on sandstone feet, rope lashings, a rope rail, a "
              "leaning ladder, a brass pulley on the jib, a rope to a stave bucket full of sand"),
    "GoldPile_S": dict(
        what="Small heap of gold coins (rooms 154, 176): scatter.",
        dims=[1.7, 1.7, 0.7], budget=300,
        style="a coin mound painted as coins, a short stack, two loose coins, a teal gem"),
    "GoldPile_M": dict(
        what="Medium heap of gold coins (rooms 154, 176).",
        dims=[2.4, 2.4, 1.0], budget=600,
        style="two coin mounds, two stacks, loose coins, a teal and a purple gem"),
    "GoldPile_L": dict(
        what="Large heap of gold coins (rooms 154, 176): a corner piece.",
        dims=[4.0, 4.0, 1.6], budget=1000,
        style="three coin mounds, three stacks, loose coins on the slopes, three gems"),
    "MarketStall": dict(
        what="Bazaar stall of the Caravan Bazaar (room 132): items are shown on its counter.",
        dims=[6.0, 3.6, 5.4], budget=2000,
        style="wood posts and rafters, a sloped awning in sand and lapis-teal stripes with a pennant valance, a "
              "sandstone counter with the frieze and a wood top, a clay jar, two sacks, a brass bowl of grain; "
              "the middle of the counter is left clear for the displayed item"),
    "Astrolabe": dict(
        what="The great brass astrolabe of the Sun Observatory (room 165).",
        dims=[4.0, 4.0, 5.0], budget=1500,
        style="brass armillary rings (horizon, meridian, two tilted rings) round a gold 8-ray sun on an axis, a "
              "brass cradle and pedestal on a stepped octagonal sandstone base with teal gems"),
    "GoldenDice_CardFan": dict(
        what="Decor of the smuggler's hall (room 176): two big golden dice and a fan of oversized golden cards. "
             "Decor only, not a game: no suits, no numbers, no stakes.",
        dims=[3.0, 2.0, 2.6], budget=800,
        style="five gold cards with lapis-panel sun backs fanned in a sandstone stand, two gold dice with lapis "
              "pips, a short coin stack"),
    "Throne_Sun": dict(
        what="The smuggler's sun throne on its dais (room 176).",
        dims=[5.0, 4.0, 7.0], budget=2000,
        style="two-step sandstone dais with the frieze and a lapis runner, gold throne with lapis cushions, a "
              "winged sun crest: gold disc, eleven rays, lapis-feathered wings"),
    "Torch_Brass": dict(
        what="Brass bowl brazier on a stand (rooms 121, 154). The fire is a Roblox effect at FirePoint.",
        dims=[1.9, 1.9, 3.0], budget=700,
        style="brass base, turned stem with rings, a wide brass bowl with the lapis frieze and teal gems, glowing "
              "coals in the socket"),
}
NAMES = list(BRIEFS)


def asset_for(name):
    b = BRIEFS[name]
    return Q.Asset(name, b["budget"], b["dims"], notes=b["style"], pivot="floor")

# ----------------------------------------------------------------- geometry helpers


def box(A, part, lo, hi, c=0.0, skip=(), edge_filter=None):
    lo2 = tuple(min(a, b) for a, b in zip(lo, hi))
    hi2 = tuple(max(a, b) for a, b in zip(lo, hi))
    return A.cbox(part, lo2, hi2, c=c, skip=skip, edge_filter=edge_filter)


def obox(A, part, center, size, R=None, c=0.0, skip=()):
    """Box of `size` centred on `center`, turned by R (skip names are in the box's own axes)."""
    hx, hy, hz = (s / 2 for s in size)
    fs = A.cbox(part, (-hx, -hy, -hz), (hx, hy, hz), c=c, skip=skip)
    M = T(center) @ (R if R is not None else Matrix.Identity(4))
    bmesh.ops.transform(A.bm, matrix=M, verts=list({v for f in fs for v in f.verts}))
    return fs


def frame_of(p0, p1, up=(0, 0, 1)):
    d = Vector(p1) - Vector(p0)
    ax = d.normalized()
    u = Vector(up)
    if abs(ax.dot(u)) > 0.97:
        u = Vector((0, 1, 0)) if abs(ax.y) < 0.9 else Vector((1, 0, 0))
    az = (u - ax * u.dot(ax)).normalized()
    ay = az.cross(ax)
    return Matrix((ax, ay, az)).transposed().to_4x4(), d.length


def beam(A, part, p0, p1, w, h=None, c=0.0, up=(0, 0, 1), skip=(), ext=0.0):
    """Square-ish beam from p0 to p1: w across (in the plane normal to `up`), h along `up`."""
    R, L = frame_of(p0, p1, up)
    return obox(A, part, (Vector(p0) + Vector(p1)) / 2, (L + 2 * ext, w, h or w), R, c, skip)


def loft(A, part, secs, n=16, e=3.0, cap_bottom=False, cap_top=True):
    """Rounded-rectangle sections (z, half width, half depth, y centre) joined bottom to top."""
    bm = A.bm
    rings = []
    for z, w, d, yc in secs:
        ring = []
        for k in range(n):
            t = 2 * math.pi * (k + 0.5) / n
            c, s = math.cos(t), math.sin(t)
            ring.append(bm.verts.new((w * math.copysign(abs(c) ** (2 / e), c),
                                      yc + d * math.copysign(abs(s) ** (2 / e), s), z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        mid = (0.0, (secs[i][3] + secs[i + 1][3]) / 2, (secs[i][0] + secs[i + 1][0]) / 2)
        for k in range(n):
            j = (k + 1) % n
            gam._face(bm, [a[k], a[j], b[j], b[k]], ("from", mid), [(0, 0), (1, 0), (1, 1), (0, 1)])
    if cap_bottom:
        gam._face(bm, rings[0], (0, 0, -1), [(v.co.x, v.co.y) for v in rings[0]])
    if cap_top:
        gam._face(bm, rings[-1], (0, 0, 1), [(v.co.x, v.co.y) for v in rings[-1]])
    return A.claim(part)


def sand_part(A, **kw):
    d = dict(pattern="sandstone", edge_light=0.32, top_light=0.14, jitter=0.05, ao_floor=0.55)
    d.update(kw)
    return A.part("sand", **d)


def gold_part(A, style="hgold", **kw):
    d = dict(pattern="metal", edge_light=0.5, top_light=0.28, jitter=0.0, ao_floor=0.55, streak=0.35)
    d.update(kw)
    return A.part(style, **d)


def lapis_part(A, style="lapis", **kw):
    d = dict(pattern="stone", edge_light=0.5, top_light=0.22, jitter=0.0, ao_floor=0.55, spots=0.06, tone=0.05)
    d.update(kw)
    return A.part(style, **d)


def wood_part(A, style="frame", **kw):
    d = dict(pattern="wood", grain=0.5, jitter=0.08, edge_light=0.6, top_light=0.25)
    d.update(kw)
    return A.part(style, **d)


def rope_part(A, **kw):
    d = dict(pattern="rope", edge_light=0.2, top_light=0.3, jitter=0.0, ao_floor=0.55, twist=2.6,
             height_grad=False)
    d.update(kw)
    return A.part("rope", uv="prim", **d)


def gem(A, style, pos, size=1.0, M=None, seed=0):
    """A cut gem pointing up: pavilion, girdle, crown, table; hard facets."""
    g = A.part(style, uv="prim", pattern="gem", edge_light=0.7, top_light=0.3, jitter=0.0, ao_floor=0.8,
               height_grad=False, smooth_angle=4.0, seed=seed)
    s = size
    A.lathe(g, [(0.0, 0.0), (0.16 * s, 0.12 * s), (0.17 * s, 0.155 * s), (0.1 * s, 0.24 * s)], n=6,
            cap_bottom=False, cap_top=True,
            matrix=T(pos) @ (M if M is not None else Matrix.Identity(4)))
    return g

# ----------------------------------------------------------------- paint helpers


def shade_ref(col, style):
    """How much darker/lighter a texel is than its part's base colour (AO, edges, light):
    carried onto a colour painted over it, so a painted band keeps the folds and edges."""
    base = Q.lin(Q.PAL[style][0])
    k = col.mean(1) / max(base.mean(), 1e-6)
    return np.clip(k, 0.45, 1.7)[:, None]


def over(ctx, alpha, hexc, ref, gclass=None):
    col, cls = ctx["col"], ctx["cls"]
    tgt = np.tile(Q.lin(hexc), (len(col), 1)) * shade_ref(col, ref)
    col[:] = Q._mix(col, tgt, np.clip(alpha, 0, 1))
    if gclass is not None:
        cls[alpha > 0.5] = gclass


def face_u(P, FN):
    """Distance along a box face: x on faces turned to +-Y, y on faces turned to +-X."""
    return np.where(np.abs(FN[:, 1]) >= np.abs(FN[:, 0]), P[:, 0], P[:, 1])


def paint_frieze(ctx, mask, u, z0, z1, ref, period=None, lines=0.06):
    tri, line = Q.frieze(u, ctx["P"][:, 2], z0, z1, period, lines)
    over(ctx, tri * mask, LAPIS_HEX, ref, 0)
    over(ctx, line * mask, GOLD_HEX, ref, 2)


def pid_in(ctx, parts):
    return np.isin(ctx["pid"], [p["id"] for p in parts])

# ----------------------------------------------------------------- chests


def chest(A, rare):
    W, D = (3.4, 2.2) if rare else (3.0, 2.0)
    hw, hd = W / 2, D / 2
    G = "brightgold" if rare else "hgold"
    golds = []

    def gp(**kw):
        p = gold_part(A, G, sheen=0.3 if rare else 0.0, **kw)
        golds.append(p)
        return p
    if rare:
        box(A, gp(seed=1), (-hw - 0.16, -hd - 0.16, 0), (hw + 0.16, hd + 0.16, 0.16), c=0.045, skip=("bottom",))
        box(A, gp(seed=2), (-hw - 0.06, -hd - 0.06, 0.16), (hw + 0.06, hd + 0.06, 0.36), c=0.04, skip=("bottom",))
        zb = 0.36
    else:
        box(A, gp(seed=1), (-hw - 0.08, -hd - 0.08, 0), (hw + 0.08, hd + 0.08, 0.18), c=0.04, skip=("bottom",))
        zb = 0.18
    zt = zb + (1.2 if rare else 1.1)
    if rare:
        body = lapis_part(A, "tomblapis", seed=3)
    else:
        body = sand_part(A, blocks=(0.75, 0.37), block_z0=zb, seed=3, jitter=0.0)
    box(A, body, (-hw, -hd, zb), (hw, hd, zt), c=0.05, skip=("bottom", "top"))
    cw = 0.27 if rare else 0.2
    corner = gp(seed=4)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(A, corner, (sx * (hw - cw), sy * (hd - cw), zb), (sx * (hw + 0.05), sy * (hd + 0.05), zt - 0.12),
                c=0.03, skip=("bottom",))
    rim = gp(seed=5)
    box(A, rim, (-hw - 0.06, -hd - 0.06, zt - 0.16), (hw + 0.06, hd + 0.06, zt + 0.04), c=0.03)
    # domed lid: a half ellipse extruded along X
    zl = zt + 0.04
    LH = 0.95 if rare else 0.8
    lid = lapis_part(A, "tomblapis" if rare else "lapis", seed=6, edge_light=0.55, top_light=0.3)
    N = 10
    arc = [(hd * math.cos(math.pi * i / N), zl + LH * math.sin(math.pi * i / N)) for i in range(N + 1)]
    A.prism(lid, [(-hw + 0.04, y, z) for y, z in arc], (W - 0.08, 0, 0), c=0.035, front_only=False)
    A.drop(lambda f: f[A.L_pid] == lid["id"] + 1 and f.normal.z < -0.95)
    bw = 0.3 if rare else 0.24
    for i, bx in enumerate((-(hw - 0.04 - bw / 2), 0.0, hw - 0.04 - bw / 2)):
        band = gp(seed=7 + i)
        outer = [(bx - bw / 2, (hd + 0.05) * math.cos(math.pi * k / N), zl + (LH + 0.05) * math.sin(math.pi * k / N))
                 for k in range(N + 1)]
        inner = [(bx - bw / 2, (hd - 0.03) * math.cos(math.pi * k / N), zl + (LH - 0.03) * math.sin(math.pi * k / N))
                 for k in range(N, -1, -1)]
        A.prism(band, outer + inner, (bw, 0, 0), c=0.02, front_only=False)
    # lock plate (a shield) with a raised scarab
    plate = gp(seed=12)
    pw = 0.9 if rare else 0.74
    zc = zt - 0.16
    shield = [(-pw / 2, zc + 0.3), (-pw / 2 + 0.1, zc + 0.39), (pw / 2 - 0.1, zc + 0.39), (pw / 2, zc + 0.3),
              (pw / 2, zc - 0.18), (0.0, zc - 0.46), (-pw / 2, zc - 0.18)]
    A.prism(plate, [(x, hd, z) for x, z in shield], (0, 0.09, 0), c=0.025, skip_back=True)
    scar = gold_part(A, G, uv="prim", smooth_angle=75.0, streak=0.2, seed=13)
    yb = hd + 0.075
    A.lathe(scar, [(0.15, 0.0), (0.14, 0.05), (0.1, 0.1), (0.0, 0.125)], n=10, cap_bottom=False,
            matrix=T((0, yb, zc - 0.04)) @ Z2Y @ Sc(1.0, 1.3, 1.0))
    A.lathe(scar, [(0.075, 0.0), (0.06, 0.04), (0.0, 0.06)], n=8, cap_bottom=False,
            matrix=T((0, yb, zc + 0.24)) @ Z2Y @ Sc(1.0, 0.8, 1.0))
    A.stamp("scarab", (0, hd + 0.09, zc), (0, 1, 0), (0, 0, 1), 0.62, pids={plate["id"]},
            depth=0.05, color=BGOLD_HEX, wing=LAPIS_HEX, feather=BGOLD_HEX, rim="#5A3406", glow="#FFF4C0",
            wings=False, gclass=2)
    A.extra["points"] = {"SparklePoint": (0.0, 0.0, zl + LH + (0.45 if rare else 0.15))}
    if rare:
        # the sun radiating from the lock over the lid and the body front
        # the zone's 8-ray sun rising from behind the lock, on the LID only
        A.stamp("sun8", (0, hd, zl), (0, 1, 0), (0, 0, 1), 2.6, pids={lid["id"]}, depth=1.4,
                facing=0.12, color=BGOLD_HEX, rim="#6B4508", r0=0.24, gap=0.06, wb=0.11, short=0.72,
                rim_w=0.016, gclass=2)
        # a raised faceted purple gem in a gold setting on top of the lid
        top = zl + LH
        sett = gold_part(A, G, uv="prim", smooth_angle=70.0, seed=15)
        A.lathe(sett, [(0.42, top - 0.06), (0.45, top + 0.05), (0.34, top + 0.1)], n=10, cap_bottom=False,
                cap_top=True)
        gem(A, "gempurple", (0, 0, top + 0.02), size=2.2, seed=16)
        for sx in (-1, 1):
            A.stamp("gem", (sx * hw, 0, (zb + zt) / 2), (sx, 0, 0), (0, 0, 1), 0.5, pids={body["id"]}, depth=0.05,
                    gem_cols=("#A64DFF", "#5B22A6", "#E7C4FF", "#2A0E52"), rim="#F2C443", gclass=0)
    for p in A.parts:                          # the reward the player walks up to: 1.3x texels
        p.setdefault("uv_scale", 1.3)

    def paint_fn(asset, ctx):
        P, FN = ctx["P"], ctx["FN"]
        if not rare:
            m = pid_in(ctx, [body]) & (np.abs(FN[:, 2]) < 0.5)
            paint_frieze(ctx, m, face_u(P, FN), zb + 0.1, zb + 0.46, "sand", period=0.46)
        else:
            # the frieze in gold on lapis: the rare chest wears more gold than the sand one
            m = pid_in(ctx, [body]) & (np.abs(FN[:, 2]) < 0.5)
            tri, line = Q.frieze(face_u(P, FN), P[:, 2], zb + 0.1, zb + 0.5, 0.5, 0.06)
            over(ctx, tri * m, BGOLD_HEX, "tomblapis", 2)
            over(ctx, line * m, BGOLD_HEX, "tomblapis", 2)
    A.extra["paint_fn"] = paint_fn
    return A


def build_Chest_Sand():
    return chest(asset_for("Chest_Sand"), rare=False)


def build_Chest_Tomb():
    return chest(asset_for("Chest_Tomb"), rare=True)

# ----------------------------------------------------------------- sarcophagus


def build_Sarcophagus():
    A = asset_for("Sarcophagus")
    pl = sand_part(A, blocks=(0.7, 0.42), seed=1)
    box(A, pl, (-1.1, -0.78, 0), (1.1, 0.78, 0.42), c=0.05, skip=("bottom",))
    body = lapis_part(A, seed=2, edge_light=0.45)
    secs = [(0.40, 0.64, 0.45, 0.0), (0.8, 0.68, 0.48, 0.0), (2.0, 0.81, 0.55, 0.0), (3.1, 0.93, 0.61, 0.0),
            (3.85, 0.98, 0.63, 0.0), (4.3, 0.97, 0.62, 0.0), (4.5, 0.86, 0.56, -0.02)]
    loft(A, body, secs, n=20, e=3.2, cap_bottom=False, cap_top=True)
    hood = lapis_part(A, seed=3, edge_light=0.5, top_light=0.3)
    hs = [(4.22, 1.05, 0.50, -0.04), (4.75, 0.95, 0.53, -0.02), (5.3, 0.77, 0.53, 0.0), (5.68, 0.62, 0.50, -0.02),
          (5.9, 0.44, 0.40, -0.04), (6.0, 0.2, 0.2, -0.05)]
    loft(A, hood, hs, n=20, e=2.6, cap_bottom=False, cap_top=True)
    face = A.part("facegold", uv="prim", pattern="metal", edge_light=0.35, top_light=0.25, jitter=0.0,
                  smooth_angle=80.0, streak=0.1, ao_floor=0.6, uv_scale=2.0)
    A.lathe(face, [(0.37, 0.0), (0.36, 0.08), (0.3, 0.16), (0.18, 0.22), (0.0, 0.235)], n=14, cap_bottom=False,
            matrix=T((0, 0.34, 5.02)) @ Z2Y @ Sc(1.0, 1.32, 1.0))
    A.stamp("maskface", (0, 0.6, 5.04), (0, 1, 0), (0, 0, 1), 0.98, pids={face["id"]}, depth=0.3, facing=0.3,
            gclass=0)
    boss = gold_part(A, "brightgold", uv="prim", smooth_angle=75.0, seed=4)
    A.lathe(boss, [(0.12, 0.0), (0.12, 0.04), (0.08, 0.075), (0.0, 0.085)], n=10, cap_bottom=False,
            matrix=T((0, 0.47, 5.6)) @ Z2Y)
    # the headdress lappets falling on the chest either side of the face (striped in paint_fn)
    lap = lapis_part(A, seed=5, edge_light=0.45)
    for sx in (-1, 1):
        poly = [(0.32, 4.78), (0.6, 4.78), (0.67, 3.86), (0.52, 3.72), (0.32, 3.8)]
        A.prism(lap, [(sx * x, 0.6, z) for x, z in poly], (0, 0.1, 0), c=0.025, front_only=False)
    # a wedge nose on the mask
    nose = A.part("facegold", edge_light=0.4, top_light=0.25, jitter=0.0, pattern="metal", streak=0.0, uv_scale=2.0)
    A.prism(nose, [(-0.045, 0.57, 5.1), (-0.045, 0.66, 4.93), (-0.045, 0.57, 4.9)], (0.09, 0, 0), c=0.012,
            front_only=False)
    # folded arms in low relief (round forearms, cuffs, hands): the left forearm crosses over
    for sx, yf in ((1, 0.0), (-1, 0.09)):
        arm = gold_part(A, "hgold", uv="prim", smooth_angle=70.0, seed=10 + sx, streak=0.2)
        p0 = Vector((sx * 0.6, 0.6 + yf, 3.15))
        p1 = Vector((-sx * 0.3, 0.7 + yf, 3.75))
        A.sweep(arm, [tuple(p0), tuple(p1)], 0.12, n=8, cap0=True, cap1=True)
        cuff = lapis_part(A, uv="prim", smooth_angle=70.0, seed=12 + sx, edge_light=0.4)
        A.sweep(cuff, [tuple(p0 + (p1 - p0) * 0.6), tuple(p0 + (p1 - p0) * 0.76)], 0.145, n=8, cap0=True, cap1=True)
        hand = gold_part(A, "hgold", uv="prim", smooth_angle=75.0, seed=14 + sx)
        d = (p1 - p0).normalized()
        A.lathe(hand, [(0.0, -0.12), (0.12, -0.08), (0.145, 0.0), (0.11, 0.08), (0.0, 0.12)], n=8,
                matrix=T(p1 + d * 0.08) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4() @ Sc(1.0, 0.75, 1.1))
    # scarab on the belly: a raised gold dome over a painted winged scarab
    scar = gold_part(A, "brightgold", uv="prim", smooth_angle=75.0, seed=16, streak=0.2)
    A.lathe(scar, [(0.17, 0.0), (0.16, 0.05), (0.11, 0.11), (0.0, 0.14)], n=10, cap_bottom=False,
            matrix=T((0, 0.555, 2.72)) @ Z2Y @ Sc(1.0, 1.3, 1.0))
    A.stamp("scarab", (0, 0.6, 2.75), (0, 1, 0), (0, 0, 1), 1.3, pids={body["id"]}, depth=0.35, facing=0.25,
            color=GOLD_HEX, wing="#2FA39C", feather=BGOLD_HEX, rim="#5A3406", glow="#FFF0B0", sun=BGOLD_HEX,
            gclass=2)
    A.extra["points"] = {}

    def paint_fn(asset, ctx):
        P, FN, pid = ctx["P"], ctx["FN"], ctx["pid"]
        x, z = P[:, 0], P[:, 2]
        e = max(0.012, Q.AA_STUD)
        mb = pid == body["id"]
        # horizontal gold bands (foot, knees, thighs) and a gold centre strip down the front
        bands = np.zeros(len(P))
        for z0, z1 in ((0.4, 0.6), (1.32, 1.46), (2.12, 2.26)):
            bands = np.maximum(bands, Q.smooth(-e, e, z - z0) * Q.smooth(-e, e, z1 - z))
        strip = Q.smooth(-e, e, 0.11 - np.abs(x)) * Q.smooth(-e, e, z - 0.6) * Q.smooth(-e, e, 2.12 - z) \
            * (FN[:, 1] > 0.2)
        over(ctx, np.maximum(bands, strip) * mb, GOLD_HEX, "lapis", 2)
        # side strips: a gold line down each side edge
        side = Q.smooth(-e, e, np.abs(FN[:, 0]) - 0.75) * Q.smooth(-e, e, z - 0.6) * Q.smooth(-e, e, 3.0 - z)
        over(ctx, side * mb * (Q.smooth(-e, e, 0.07 - np.abs(P[:, 1] - 0.0))), GOLD_HEX, "lapis", 2)
        # broad collar on the chest: concentric gold and lapis rings
        r = np.hypot(x, (z - 4.62) * 1.15)
        col_m = mb & (FN[:, 1] > -0.1) & (z > 3.7)
        ring = np.mod((r - 0.38) / 0.11, 1.0)
        inside = Q.smooth(-e, e, r - 0.38) * Q.smooth(-e, e, 1.04 - r)
        goldring = inside * (Q.smooth(0.0, 0.08, ring) * (1 - Q.smooth(0.5, 0.58, ring)))
        over(ctx, goldring * col_m, GOLD_HEX, "lapis", 2)
        beads = inside * (1 - Q.smooth(0.0, 0.06, np.abs(np.mod(np.arctan2(z - 4.62, x) * 8.0, 1.0) - 0.5) - 0.38))
        over(ctx, beads * col_m * (ring > 0.6) * 0.8, "#0E4645", "lapis", 0)
        # hood: gold stripes round the head, a gold frame round the face
        mh = pid == hood["id"]
        st = np.mod((z - 4.22) / 0.17, 1.0)
        stripes = Q.smooth(0.42, 0.47, st) * (1 - Q.smooth(0.9, 0.95, st))
        de = np.hypot(x / 0.42, (z - 5.02) / 0.56)
        frame = Q.smooth(0.98, 1.0, de) * (1 - Q.smooth(1.1, 1.12, de)) * (FN[:, 1] > 0.2)
        aroundface = Q.smooth(0.96, 1.0, de)
        over(ctx, stripes * mh * aroundface * Q.smooth(-e, e, 5.78 - z), GOLD_HEX, "lapis", 2)
        ml = pid == lap["id"]
        ls = np.mod((z - 3.72) / 0.17, 1.0)
        over(ctx, Q.smooth(0.45, 0.5, ls) * (1 - Q.smooth(0.9, 0.95, ls)) * ml, GOLD_HEX, "lapis", 2)
        over(ctx, frame * mh, GOLD_HEX, "lapis", 2)
        # plinth frieze
        mp = (pid == pl["id"]) & (np.abs(FN[:, 2]) < 0.5)
        paint_frieze(ctx, mp, face_u(P, FN), 0.08, 0.34, "sand", period=0.33)
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- scaffold


def build_Scaffold_Wood():
    A = asset_for("Scaffold_Wood")
    XL, XR = -3.5, 1.1
    YF, YB = 1.2, -1.2
    PW = 0.42
    feet = sand_part(A, seed=1)
    for x in (XL, XR):
        for y in (YF, YB):
            box(A, feet, (x - 0.42, y - 0.42, 0), (x + 0.42, y + 0.42, 0.32), c=0.05, skip=("bottom",))
    for i, (x, y) in enumerate(((XL, YF), (XR, YF), (XL, YB), (XR, YB))):
        p = wood_part(A, "frame", seed=10 + i, grain_axis=(0, 0, 1))
        box(A, p, (x - PW / 2, y - PW / 2, 0.32), (x + PW / 2, y + PW / 2, 5.9), c=0.04, skip=("bottom", "top"))
    jib = wood_part(A, "frame", seed=20, grain_axis=(1, 0, 0))
    box(A, jib, (XL - 0.4, YF - 0.24, 5.2), (3.95, YF + 0.24, 5.62), c=0.05)
    bk = wood_part(A, "frame", seed=21, grain_axis=(1, 0, 0))
    box(A, bk, (XL - 0.4, YB - 0.24, 5.2), (XR + 0.4, YB + 0.24, 5.62), c=0.05)
    for i, x in enumerate((XL, XR)):
        yb = wood_part(A, "frame", seed=22 + i, grain_axis=(0, 1, 0))
        box(A, yb, (x - 0.22, YB - 0.5, 5.62), (x + 0.22, YF + 0.5, 6.0), c=0.05, skip=("bottom",))
    # deck on two beams
    for i, y in enumerate((YF, YB)):
        b = wood_part(A, "frame", seed=30 + i, grain_axis=(1, 0, 0))
        box(A, b, (XL - 0.3, y - 0.24, 2.55), (XR + 0.3, y + 0.24, 2.85), c=0.04)
    deck = wood_part(A, "plank", seed=32, grain_axis=(0, 1, 0), boards=((1, 0, 0), 0.46), grain=0.45, jitter=0.0)
    box(A, deck, (XL - 0.35, YB - 0.4, 2.85), (XR + 0.35, YF + 0.4, 3.05), c=0.035)
    # X braces front and back, diagonals on the sides, knee braces at the top
    k = 0
    for y, s in ((YF, 1), (YB, -1)):
        for j, (za, zb) in enumerate(((0.6, 2.5), (2.5, 0.6))):
            br = wood_part(A, "plank", seed=40 + k, jitter=0.12)
            k += 1
            yy = y + s * 0.28                     # both diagonals in one plane: they cross
            beam(A, br, (XL + 0.12, yy, za), (XR - 0.12, yy, zb), 0.26, 0.12, up=(0, 1, 0), skip=("left", "right"))
        for (xa, za, xb, zb) in ((XL + 0.15, 4.45, XL + 1.05, 5.22), (XR - 0.15, 4.45, XR - 1.05, 5.22)):
            br = wood_part(A, "plank", seed=40 + k, jitter=0.12)
            k += 1
            beam(A, br, (xa, y + s * 0.3, za), (xb, y + s * 0.3, zb), 0.22, 0.12, up=(0, 1, 0),
                 skip=("left", "right"))
    for x, s in ((XL, -1), (XR, 1)):
        br = wood_part(A, "plank", seed=40 + k, jitter=0.12)
        k += 1
        beam(A, br, (x + s * 0.28, YB + 0.12, 0.6), (x + s * 0.28, YF - 0.12, 2.5), 0.26, 0.12, up=(1, 0, 0),
             skip=("left", "right"))
    knee = wood_part(A, "plank", seed=60, jitter=0.12)
    beam(A, knee, (XR + 0.15, YF + 0.3, 3.7), (XR + 1.7, YF + 0.3, 5.22), 0.24, 0.12, up=(0, 1, 0),
         skip=("left", "right"))
    # rope lashings round the posts (square wraps), a rope rail along the deck front
    lash = rope_part(A, twist=3.2, smooth_angle=0.0)
    for x in (XL, XR):
        for y in (YF, YB):
            for z0 in (2.2, 4.9):
                A.lathe(lash, [(0.305, z0), (0.335, z0 + 0.04), (0.335, z0 + 0.24), (0.305, z0 + 0.28)], n=4,
                        phase=math.pi / 4, center=(x, y), cap_bottom=False, cap_top=False)
    rail = rope_part(A)
    pts = [(XL + 0.21 + (XR - XL - 0.42) * t, YF + 0.16, 4.05 - 0.28 * math.sin(math.pi * t))
           for t in np.linspace(0, 1, 8)]
    A.sweep(rail, pts, 0.055, n=5, cap0=False, cap1=False)
    # ladder leaning on the deck front
    lx0, lx1 = -3.35, -1.9
    bot, top = Vector((0, 2.78, 0.0)), Vector((0, YF + 0.45, 3.42))
    for i, lx in enumerate((lx0, lx1)):
        rl = wood_part(A, "plank", seed=70 + i, jitter=0.06, grain=0.4)
        beam(A, rl, (lx, bot.y, bot.z), (lx, top.y, top.z), 0.22, 0.15, c=0.03, up=(1, 0, 0))
    rung = wood_part(A, "frame", seed=72, jitter=0.0, grain=0.3)
    for t in np.linspace(0.1, 0.9, 7):
        p = bot + (top - bot) * t
        beam(A, rung, (lx0, p.y, p.z), (lx1, p.y, p.z), 0.13, 0.12, up=(0, 0, 1), skip=("left", "right"))
    # pulley under the jib end
    px, pz, pr = 3.55, 4.72, 0.34
    brass = gold_part(A, "hgold", seed=80)
    for s in (-1, 1):
        box(A, brass, (px - 0.07, YF + s * 0.1, pz - 0.05), (px + 0.07, YF + s * 0.16, 5.2), c=0.015,
            skip=("top",))
    wheel = A.part("frame", uv="prim", pattern="wood", grain=0.3, jitter=0.0, edge_light=0.55, top_light=0.3,
                   smooth_angle=50.0, seed=81)
    A.lathe(wheel, [(0.0, -0.1), (0.3, -0.09), (pr, -0.07), (pr, -0.03), (0.29, 0.0), (pr, 0.03), (pr, 0.07),
                    (0.3, 0.09), (0.0, 0.1)], n=12, matrix=T((px, YF, pz)) @ Z2Y)
    hub = A.part("frame", uv="prim", pattern="wood", grain=0.3, jitter=0.0, edge_light=0.5, top_light=0.3)
    A.lathe(hub, [(0.07, -0.2), (0.07, 0.2)], n=6, cap_bottom=True, cap_top=True, matrix=T((px, YF, pz)) @ Z2Y)
    hang = rope_part(A, seed=3)
    bx = px + pr - 0.04
    A.sweep(hang, [(bx, YF, pz), (bx, YF, 3.6), (bx, YF, 2.66)], 0.045, n=5, cap0=False, cap1=False)
    tie = rope_part(A, seed=4)
    A.sweep(tie, [(px - pr + 0.04, YF, pz), (XR + 0.6, YF + 0.06, 3.0), (XR + 0.24, YF + 0.08, 2.12)], 0.045, n=5,
            cap0=False, cap1=True)
    cleat = gold_part(A, "hgold", seed=82)
    box(A, cleat, (XR + 0.21, YF - 0.07, 1.98), (XR + 0.31, YF + 0.07, 2.22), c=0.015, skip=("left",))
    # stave bucket full of sand on a two-line bridle
    cx, cy = bx, YF
    knob = gold_part(A, "hgold", uv="prim", smooth_angle=70.0, seed=83)
    A.lathe(knob, [(0.0, 2.56), (0.08, 2.6), (0.08, 2.68), (0.0, 2.72)], n=6, center=(cx, cy))
    bridle = rope_part(A, seed=5)
    for s in (-1, 1):
        A.sweep(bridle, [(cx, cy, 2.6), (cx + s * 0.42, cy, 2.17)], 0.035, n=4, cap0=False, cap1=False)
    bucket = wood_part(A, "plank", uv="prim", pattern="staves", staves=12, cx=cx, cy=cy, jitter=0.0,
                       smooth_angle=62.0, seed=84)
    A.lathe(bucket, [(0.33, 1.55), (0.43, 2.1), (0.47, 2.14), (0.47, 2.2), (0.41, 2.2), (0.38, 2.12)], n=12,
            center=(cx, cy), cap_bottom=True, cap_top=False)
    sandfill = A.part("sand", uv="prim", pattern="sandstone", edge_light=0.2, top_light=0.35, jitter=0.0,
                      smooth_angle=80.0)
    A.lathe(sandfill, [(0.4, 2.1), (0.3, 2.26), (0.12, 2.33), (0.0, 2.35)], n=12, center=(cx, cy),
            cap_bottom=False)
    A.extra["points"] = {"BasketPoint": (cx, cy, 2.35)}
    for p in A.parts:                          # big, plain, seen from across the pit: 0.78x texels
        p.setdefault("uv_scale", 0.78)

    def paint_fn(asset, ctx):
        P, pid = ctx["P"], ctx["pid"]
        m = pid == bucket["id"]
        z = P[:, 2]
        hoops = np.zeros(len(P))
        for z0 in (1.68, 1.98):
            hoops = np.maximum(hoops, Q.smooth(-0.01, 0.01, z - z0) * Q.smooth(-0.01, 0.01, z0 + 0.08 - z))
        over(ctx, hoops * m, GOLD_HEX, "plank", 2)
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- gold piles


def mound(A, part, cx, cy, R, H, n=14, rings=4, seed=0.0):
    """Lumpy cone of coins on the floor: polar grid, apex at the top, rim just under z = 0."""
    bm = A.bm
    apex = bm.verts.new((cx, cy, H))
    rv = []
    for i in range(1, rings + 1):
        f = i / rings
        ring = []
        for k in range(n):
            th = 2 * math.pi * (k + 0.5 * (i % 2)) / n
            wob = 1 + 0.08 * math.sin(3 * th + seed) + 0.05 * math.sin(5 * th + 2.1 * seed)
            r = R * f * wob
            h = H * (1 - f ** 2) ** 0.85 * (1 + 0.07 * math.sin(4 * th + seed * 1.7)) if i < rings else 0.0
            ring.append(bm.verts.new((cx + r * math.cos(th), cy + r * math.sin(th), h)))
        rv.append(ring)
    ctr = (cx, cy, -R)
    for k in range(n):
        j = (k + 1) % n
        gam._face(bm, [apex, rv[0][k], rv[0][j]], ("from", ctr), [(0, 0), (1, 0), (0, 1)])
    for i in range(rings - 1):
        a, b = rv[i], rv[i + 1]
        for k in range(n):
            j = (k + 1) % n
            gam._face(bm, [a[k], b[k], b[j], a[j]], ("from", ctr), [(0, 0), (1, 0), (1, 1), (0, 1)])
    return A.claim(part)


def pile(A, mounds, stacks, loose, gems, coin_r=0.17, seed=0):
    # the heaps get 2x the kit's texel density (uv_scale): a coin is ~0.3 stud, at the
    # kit's ~24 px/stud it would be 7 px and the heap would read as a lumpy sand mound
    heap = A.part("coingold", pattern="coins", cell=0.3, coin_r=0.15, edge_light=0.25, top_light=0.2, jitter=0.0,
                  ao_floor=0.5, seed=seed, uv_scale=2.0, height_grad=False)
    for i, (cx, cy, R, H) in enumerate(mounds):
        mound(A, heap, cx, cy, R, H, n=14 if R > 1.2 else 12, rings=4 if R > 0.9 else 3, seed=seed + i * 1.9)

    def height(x, y):
        h = 0.0
        for cx, cy, R, H in mounds:
            f = math.hypot(x - cx, y - cy) / R
            if f < 1:
                h = max(h, H * (1 - f * f) ** 0.85)
        return h

    def normal(x, y):
        e = 0.05
        dx = (height(x + e, y) - height(x - e, y)) / (2 * e)
        dy = (height(x, y + e) - height(x, y - e)) / (2 * e)
        return Vector((-dx, -dy, 1.0)).normalized()
    for i, (x, y, h) in enumerate(stacks):
        z0 = max(0.0, height(x, y) * 0.55)
        st = A.part("coingold", uv="prim", pattern="coin", coin_t=0.085, h0=z0, center=(x, y, z0), axis=(0, 0, 1),
                    R=coin_r, edge_light=0.6, top_light=0.45, jitter=0.0, smooth_angle=70.0, seed=seed + 20 + i,
                    uv_scale=2.0)
        A.lathe(st, [(coin_r, z0), (coin_r, z0 + h)], n=12, center=(x, y), cap_bottom=False, cap_top=True)
    if isinstance(loose, int):                 # n coins scattered on the slopes and round the foot
        rng = np.random.default_rng(seed)
        pts = []
        wts = np.array([m[2] ** 2 for m in mounds])
        for k in range(loose):
            cx, cy, R, H = mounds[rng.choice(len(mounds), p=wts / wts.sum())]
            th = rng.uniform(0, 2 * math.pi)
            if k % 3 == 2:
                th = rng.uniform(0.15, 0.85) * math.pi          # every third one on the front side
            f = rng.uniform(0.3, 1.12)
            pts.append((cx + R * f * math.cos(th), cy + R * f * math.sin(th), rng.uniform(0, 6.28),
                        rng.uniform(5, 38)))
        loose = pts
    for i, (x, y, spin, tilt) in enumerate(loose):
        nrm = normal(x, y)
        tv = Vector((math.cos(spin), math.sin(spin), 0.0)) * math.tan(math.radians(tilt))
        ax = (nrm + tv).normalized()
        c = Vector((x, y, height(x, y))) + ax * 0.02
        Rm = ax.to_track_quat("Z", "Y").to_matrix().to_4x4()
        cn = A.part("coingold", uv="prim", pattern="coin", center=tuple(c), axis=tuple(ax), R=coin_r,
                    edge_light=0.7, top_light=0.4, jitter=0.0, smooth_angle=70.0, seed=seed + 40 + i)
        A.lathe(cn, [(coin_r, -0.03), (coin_r, 0.03)], n=7, cap_bottom=True, cap_top=True,
                matrix=T(c) @ Rm @ Rz(math.degrees(spin)))
    for i, (x, y, style, s, tilt) in enumerate(gems):
        h = height(x, y)
        gem(A, style, (x, y, h - 0.06 * s), size=s, M=Rx(tilt) @ Rz(17 * i), seed=seed + 60 + i)
    A.extra["points"] = {}
    return A


def build_GoldPile_S():
    A = asset_for("GoldPile_S")
    return pile(A, [(0.0, 0.0, 0.78, 0.5)], [(0.62, 0.34, 0.3), (-0.58, -0.42, 0.22)],
                5, [(-0.15, 0.22, "gemteal", 0.8, 25)], seed=1)


def build_GoldPile_M():
    A = asset_for("GoldPile_M")
    return pile(A, [(0.0, 0.0, 1.0, 0.72), (0.72, -0.42, 0.52, 0.32)],
                [(-0.9, 0.42, 0.44), (-0.5, -0.86, 0.28), (1.05, 0.38, 0.22)],
                11,
                [(0.3, -0.2, "gemteal", 0.85, 20), (-0.25, 0.35, "gempurple", 0.95, -25)], seed=7)


def build_GoldPile_L():
    A = asset_for("GoldPile_L")
    return pile(A, [(0.0, 0.0, 1.62, 1.2), (1.08, 0.72, 0.9, 0.62), (-1.08, -0.62, 0.78, 0.45)],
                [(1.42, -0.78, 0.6), (-0.25, 1.48, 0.42), (-1.45, 0.82, 0.5), (1.35, 1.25, 0.3)],
                20,
                [(0.45, 0.25, "gemteal", 1.0, 20), (-0.35, 0.55, "gempurple", 1.25, -20),
                 (0.75, -0.62, "gemteal", 0.85, 30)], seed=13)

# ----------------------------------------------------------------- market stall


def build_MarketStall():
    A = asset_for("MarketStall")
    PX, YF, YB = 2.75, 1.3, -1.35
    ZB, ZF, Y0, Y1 = 5.4, 4.35, -1.5, 2.0

    def zc(y):
        return ZB + (y - Y0) / (Y1 - Y0) * (ZF - ZB)
    counter = sand_part(A, blocks=(0.85, 0.39), seed=1)
    box(A, counter, (-2.55, 0.25, 0), (2.55, 1.45, 1.9), c=0.05, skip=("bottom", "top"))
    top = wood_part(A, "plank", seed=2, grain_axis=(1, 0, 0), boards=((0, 1, 0), 0.48), grain=0.45, jitter=0.0)
    box(A, top, (-2.7, 0.15, 1.9), (2.7, 1.6, 2.1), c=0.04)
    zfb, zbb = zc(YF) - 0.28, zc(YB) - 0.29          # tops of the front and back beams (under the rafters)
    for i, (x, y, zt) in enumerate(((-PX, YF, zfb), (PX, YF, zfb), (-PX, YB, zbb), (PX, YB, zbb))):
        p = wood_part(A, "frame", seed=10 + i, grain_axis=(0, 0, 1))
        box(A, p, (x - 0.16, y - 0.16, 0), (x + 0.16, y + 0.16, zt), c=0.035, skip=("bottom", "top"))
    fb = wood_part(A, "frame", seed=20, grain_axis=(1, 0, 0))
    box(A, fb, (-PX - 0.22, YF - 0.15, zfb - 0.26), (PX + 0.22, YF + 0.15, zfb), c=0.035)
    bb = wood_part(A, "frame", seed=21, grain_axis=(1, 0, 0))
    box(A, bb, (-PX - 0.22, YB - 0.15, zbb - 0.26), (PX + 0.22, YB + 0.15, zbb), c=0.035)
    for i, x in enumerate((-PX, 0.0, PX)):
        rf = wood_part(A, "frame", seed=22 + i)
        beam(A, rf, (x, Y0 + 0.12, zc(Y0 + 0.12) - 0.2), (x, Y1 - 0.12, zc(Y1 - 0.12) - 0.2), 0.2, 0.24, c=0.03)
    # the awning: a double-sided striped cloth over the rafters, pennant valance at the front
    cloth = A.part("canvas", uv="prim", pattern="cloth", edge_light=0.3, top_light=0.15, jitter=0.0, ao_floor=0.6,
                   fold_light=0.25, fold_dark=0.3, seed=30)
    bm = A.bm
    NC, NR = 16, 5
    th = 0.035
    X0, X1 = -3.0, 3.0

    def sag(x):
        return 0.09 * abs(math.sin(math.pi * x / PX))
    cols = []
    for i in range(NC + 1):
        x = X0 + (X1 - X0) * i / NC
        prof = []
        for j in range(NR + 1):
            y = Y0 + (Y1 - Y0) * j / NR
            prof.append((y, zc(y) - sag(x) + (0.02 if j == NR else 0.0)))
        zt = prof[-1][1]
        hem = zt - (0.52 if i % 2 == 1 else 0.36)
        prof.append((Y1 + 0.02, (zt + hem) / 2 + 0.02))
        prof.append((Y1 + 0.05, hem))
        outer, inner = [], []
        for j, (y, z) in enumerate(prof):
            ya, za = prof[max(j - 1, 0)]
            yb_, zb_ = prof[min(j + 1, len(prof) - 1)]
            t = Vector((0, yb_ - ya, zb_ - za)).normalized()
            nrm = Vector((0, -t.z, t.y))                     # up on the roof, +Y on the valance
            outer.append(bm.verts.new((x, y, z)))
            inner.append(bm.verts.new(Vector((x, y, z)) - nrm * th))
        cols.append((outer, inner))
    dist = [0.0]
    pr0 = [(v.co.y, v.co.z) for v in cols[0][0]]
    for a, b in zip(pr0[:-1], pr0[1:]):
        dist.append(dist[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
    for i in range(NC):
        (oa, ia), (ob, ib) = cols[i], cols[i + 1]
        for j in range(len(oa) - 1):
            mid = (oa[j].co + ob[j + 1].co) / 2
            gam._face(bm, [oa[j], ob[j], ob[j + 1], oa[j + 1]], ("from", mid + (ia[j].co - oa[j].co)),
                      [(oa[j].co.x, dist[j]), (ob[j].co.x, dist[j]), (ob[j + 1].co.x, dist[j + 1]),
                       (oa[j + 1].co.x, dist[j + 1])])
            gam._face(bm, [ia[j], ia[j + 1], ib[j + 1], ib[j]], ("from", mid + (oa[j].co - ia[j].co) * 2.0),
                      [(10 - ia[j].co.x, dist[j]), (10 - ia[j + 1].co.x, dist[j + 1]),
                       (10 - ib[j + 1].co.x, dist[j + 1]), (10 - ib[j].co.x, dist[j])])
        # back edge and hem edge strips
        for j, out in ((0, Vector((0, -1, 0.3))), (len(oa) - 1, Vector((0, 0.2, -1)))):
            gam._face(bm, [oa[j], ob[j], ib[j], ia[j]], out,
                      [(oa[j].co.x, 20.0), (ob[j].co.x, 20.0), (ob[j].co.x, 20.0 + th), (oa[j].co.x, 20.0 + th)])
    for i, sx in ((0, -1), (NC, 1)):
        o, n_ = cols[i]
        for j in range(len(o) - 1):
            gam._face(bm, [o[j], o[j + 1], n_[j + 1], n_[j]], (sx, 0, 0),
                      [(30.0 + sx, dist[j]), (30.0 + sx, dist[j + 1]), (30.0 + sx + th, dist[j + 1]),
                       (30.0 + sx + th, dist[j])])
    A.claim(cloth)
    # goods on the counter (the middle x -0.6..0.6 stays clear for the displayed item)
    zc0 = 2.1
    jar = A.part("clay", uv="prim", pattern="stone", edge_light=0.4, top_light=0.3, jitter=0.0, smooth_angle=70.0)
    A.lathe(jar, [(0.0, zc0), (0.26, zc0), (0.4, zc0 + 0.2), (0.44, zc0 + 0.45), (0.36, zc0 + 0.7), (0.19, zc0 + 0.84),
                  (0.17, zc0 + 0.95), (0.23, zc0 + 1.0), (0.19, zc0 + 1.03), (0.13, zc0 + 0.96)],
            n=12, center=(-2.0, 0.85), cap_bottom=False, cap_top=True)
    sack = A.part("burlap", uv="prim", pattern="cloth", edge_light=0.35, top_light=0.3, jitter=0.0, smooth_angle=70.0,
                  fold_light=0.15, fold_dark=0.2)
    A.lathe(sack, [(0.0, zc0), (0.4, zc0 + 0.02), (0.47, zc0 + 0.2), (0.44, zc0 + 0.48), (0.3, zc0 + 0.68),
                   (0.15, zc0 + 0.76), (0.2, zc0 + 0.86), (0.23, zc0 + 0.92), (0.1, zc0 + 0.96), (0.0, zc0 + 0.96)],
            n=10, center=(-1.15, 0.9), cap_bottom=False)
    sack2 = A.part("burlap", uv="prim", pattern="cloth", edge_light=0.35, top_light=0.3, jitter=0.0,
                   smooth_angle=70.0, fold_light=0.15, fold_dark=0.2, seed=3)
    A.lathe(sack2, [(0.0, zc0), (0.36, zc0 + 0.02), (0.45, zc0 + 0.2), (0.43, zc0 + 0.5), (0.47, zc0 + 0.56),
                    (0.44, zc0 + 0.6), (0.39, zc0 + 0.55)], n=10, center=(1.15, 0.9), cap_bottom=False, cap_top=False)
    grain = A.part("grain", uv="prim", pattern="stone", edge_light=0.2, top_light=0.4, jitter=0.0, smooth_angle=80.0)
    A.lathe(grain, [(0.4, zc0 + 0.53), (0.3, zc0 + 0.66), (0.14, zc0 + 0.72), (0.0, zc0 + 0.74)], n=10,
            center=(1.15, 0.9), cap_bottom=False)
    bowl = gold_part(A, "hgold", uv="prim", smooth_angle=70.0, seed=40)
    A.lathe(bowl, [(0.0, zc0), (0.2, zc0), (0.38, zc0 + 0.1), (0.48, zc0 + 0.27), (0.5, zc0 + 0.31),
                   (0.44, zc0 + 0.3)], n=12, center=(2.05, 0.8), cap_bottom=False, cap_top=False)
    grain2 = A.part("spice", uv="prim", pattern="stone", edge_light=0.2, top_light=0.4, jitter=0.0,
                    smooth_angle=80.0, seed=5)
    A.lathe(grain2, [(0.45, zc0 + 0.26), (0.3, zc0 + 0.38), (0.0, zc0 + 0.44)], n=12, center=(2.05, 0.8),
            cap_bottom=False)
    A.extra["points"] = {"DisplayPoint": (0.0, 0.88, 2.1)}

    def paint_fn(asset, ctx):
        P, FN, pid = ctx["P"], ctx["FN"], ctx["pid"]
        x = P[:, 0]
        mc = pid == cloth["id"]
        q = (x - X0) / 0.75
        f = q - np.floor(q)
        odd = np.mod(np.floor(q), 2) == 1
        e = 0.02 / 0.75
        stripe = np.where(odd, Q.smooth(0.0, e, f) * Q.smooth(0.0, e, 1 - f), 0.0)
        over(ctx, stripe * mc, LAPIS_HEX, "canvas", 0)
        mt = (pid == counter["id"]) & (np.abs(FN[:, 2]) < 0.5)
        paint_frieze(ctx, mt, face_u(P, FN), 0.25, 0.72, "sand", period=0.55)
        mj = pid == jar["id"]
        ang = np.arctan2(P[:, 1] - 0.85, P[:, 0] + 2.0)
        paint_frieze(ctx, mj, ang * 0.42, zc0 + 0.3, zc0 + 0.56, "clay", period=0.26, lines=0.04)
        ms = pid == sack["id"]
        tieb = Q.smooth(-0.01, 0.01, P[:, 2] - (zc0 + 0.74)) * Q.smooth(-0.01, 0.01, zc0 + 0.82 - P[:, 2])
        over(ctx, tieb * ms, LAPIS_HEX, "burlap", 0)
        ms2 = pid == sack2["id"]
        rim2 = Q.smooth(-0.01, 0.01, P[:, 2] - (zc0 + 0.46)) * Q.smooth(-0.01, 0.01, zc0 + 0.52 - P[:, 2])
        over(ctx, rim2 * ms2, LAPIS_HEX, "burlap", 0)
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- astrolabe


def ring_band(A, part, R, rw, hw, M, n=20):
    """Ring of rectangular section (radial rw, width hw*2) about local Z, placed by M."""
    A.lathe(part, [(R - rw / 2, -hw), (R + rw / 2, -hw), (R + rw / 2, hw), (R - rw / 2, hw), (R - rw / 2, -hw)],
            n=n, cap_bottom=False, cap_top=False, matrix=M)


def build_Astrolabe():
    A = asset_for("Astrolabe")
    C = Vector((0, 0, 3.2))
    s1 = sand_part(A, uv="prim", smooth_angle=8.0, seed=1)
    A.lathe(s1, [(2.0, 0.0), (2.0, 0.3), (1.93, 0.37)], n=8, phase=math.pi / 8, cap_bottom=False, cap_top=True)
    s2 = sand_part(A, uv="prim", smooth_angle=8.0, seed=2)
    A.lathe(s2, [(1.52, 0.34), (1.52, 0.64), (1.45, 0.7)], n=8, phase=math.pi / 8, cap_bottom=False, cap_top=True)
    ped = gold_part(A, "hgold", uv="prim", smooth_angle=60.0, seed=3)
    A.lathe(ped, [(0.72, 0.68), (0.74, 0.8), (0.52, 0.92), (0.4, 1.08), (0.34, 1.26), (0.44, 1.36), (0.34, 1.48)],
            n=12, cap_bottom=False, cap_top=True)
    cradle = gold_part(A, "hgold", uv="prim", smooth_angle=60.0, seed=4)
    Rc = 1.75
    pts = [(0.0, Rc * math.cos(a), C.z - Rc * math.sin(a)) for a in np.linspace(0, math.pi, 13)]
    A.sweep(cradle, pts, 0.09, n=4, cap0=True, cap1=True)
    horizon = gold_part(A, "hgold", uv="prim", smooth_angle=40.0, seed=5)
    ring_band(A, horizon, 1.76, 0.12, 0.2, T(C), n=24)
    merid = gold_part(A, "brightgold", uv="prim", smooth_angle=40.0, seed=6)
    ring_band(A, merid, 1.61, 0.12, 0.19, T(C) @ Z2Y, n=24)
    equ = gold_part(A, "hgold", uv="prim", smooth_angle=40.0, seed=7)
    ring_band(A, equ, 1.4, 0.1, 0.16, T(C) @ Rx(28) @ Rz(10), n=20)
    ecl = gold_part(A, "hgold", uv="prim", smooth_angle=40.0, seed=8)
    ring_band(A, ecl, 1.2, 0.1, 0.14, T(C) @ Rz(38) @ Z2X, n=20)
    axis = gold_part(A, "hgold", uv="prim", smooth_angle=60.0, seed=9)
    A.lathe(axis, [(0.06, 1.46), (0.06, C.z + 1.6)], n=6, cap_bottom=False, cap_top=False)
    sun = gold_part(A, "brightgold", uv="prim", smooth_angle=70.0, streak=0.2, seed=10)
    A.lathe(sun, [(0.0, -0.52), (0.27, -0.45), (0.46, -0.25), (0.52, 0.0), (0.46, 0.25), (0.27, 0.45), (0.0, 0.52)],
            n=12, matrix=T(C))
    rays = gold_part(A, "brightgold", seed=11, streak=0.0)
    for k in range(8):
        a = math.radians(k * 45 + 22.5)
        L = 1.08 if k % 2 == 0 else 0.88
        d = Vector((math.cos(a), 0, math.sin(a)))
        pp = Vector((-math.sin(a), 0, math.cos(a)))
        base = C + d * 0.4
        tri = [base + pp * 0.21 + Vector((0, -0.06, 0)), C + d * L + Vector((0, -0.06, 0)),
               base - pp * 0.21 + Vector((0, -0.06, 0))]
        A.prism(rays, tri, (0, 0.12, 0), c=0.02, front_only=False)
    for (dx, dz) in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        p = C + Vector((dx, 0, dz)) * 1.61
        g = A.part("gemteal", uv="prim", pattern="gem", edge_light=0.7, top_light=0.3, jitter=0.0, ao_floor=0.8,
                   height_grad=False, smooth_angle=4.0)
        A.lathe(g, [(0.0, -0.17), (0.17, 0.0), (0.0, 0.17)], n=4, phase=0.0, matrix=T(p) @ Z2Y)
    fin = gold_part(A, "brightgold", uv="prim", smooth_angle=70.0, seed=12)
    zt = C.z + 1.61 + 0.1
    A.lathe(fin, [(0.0, zt - 0.06), (0.11, zt), (0.13, zt + 0.1), (0.08, zt + 0.19), (0.0, zt + 0.22)], n=8)
    for k in range(8):
        a = math.pi / 8 + 2 * math.pi * k / 8 + math.pi / 8
        n_ = Vector((math.cos(a), math.sin(a), 0))
        A.stamp("gem", tuple(n_ * 1.52 * math.cos(math.pi / 8) + Vector((0, 0, 0.47))), tuple(n_), (0, 0, 1), 0.34,
                pids={s2["id"]}, depth=0.08, facing=0.8, gclass=0)
    A.extra["points"] = {"SunPoint": tuple(C)}

    def paint_fn(asset, ctx):
        P, FN, pid = ctx["P"], ctx["FN"], ctx["pid"]
        m = (pid == s1["id"]) & (np.abs(FN[:, 2]) < 0.5)
        ang = np.arctan2(P[:, 1], P[:, 0])
        paint_frieze(ctx, m, ang * 2.0, 0.05, 0.27, "sand", period=0.3)
        # brass rings: an engraved scale (tick marks) on the meridian's front face
        mm = (pid == merid["id"]) & (np.abs(FN[:, 1]) > 0.8)
        a2 = np.arctan2(P[:, 2] - C.z, P[:, 0])
        tick = 1 - Q.smooth(0.0, 0.08, np.abs(np.mod(a2 * 36 / (2 * math.pi), 1.0) - 0.5) - 0.4)
        yy = np.abs(P[:, 1])
        over(ctx, tick * mm * Q.smooth(0.05, 0.07, yy), "#7A4A12", "brightgold", 2)
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- dice and cards


PIPS = {1: [(0, 0)], 2: [(-1, 1), (1, -1)], 3: [(-1, 1), (0, 0), (1, -1)],
        4: [(-1, -1), (-1, 1), (1, -1), (1, 1)], 5: [(-1, -1), (-1, 1), (1, -1), (1, 1), (0, 0)],
        6: [(-1, -1), (-1, 0), (-1, 1), (1, -1), (1, 0), (1, 1)]}


def die(A, pos, s, rz, faces, seed=0, tilt=None):
    d = gold_part(A, "hgold", seed=seed, streak=0.3, sheen=0.3, edge_light=0.35, uv_scale=1.7)
    M = T(pos) @ Rz(rz) @ (tilt if tilt is not None else Matrix.Identity(4))
    obox(A, d, (0, 0, 0), (s, s, s), Matrix.Identity(4), c=0.13 * s)
    fs = A.faces_of([d["id"]])
    bmesh.ops.transform(A.bm, matrix=M, verts=list({v for f in fs for v in f.verts}))
    R3 = M.to_3x3()
    axes = {"top": ((0, 0, 1), (0, 1, 0)), "front": ((0, 1, 0), (0, 0, 1)), "back": ((0, -1, 0), (0, 0, 1)),
            "right": ((1, 0, 0), (0, 0, 1)), "left": ((-1, 0, 0), (0, 0, 1)), "bottom": ((0, 0, -1), (0, 1, 0))}
    for key, num in faces.items():
        nl, ul = (Vector(v) for v in axes[key])
        rl = ul.cross(nl)
        for a, b in PIPS[num]:
            pl = nl * (s / 2) + (rl * a + ul * b) * 0.25 * s
            A.stamp("pip", M @ pl, R3 @ nl, R3 @ ul, 0.235 * s, pids={d["id"]}, depth=0.04, facing=0.8, gclass=0)
    return d


def build_GoldenDice_CardFan():
    A = asset_for("GoldenDice_CardFan")
    # the cards stand fanned in a heap of coins (an oval mound)
    heap = A.part("coingold", pattern="coins", cell=0.3, coin_r=0.15, edge_light=0.25, top_light=0.2, jitter=0.0,
                  ao_floor=0.5, seed=3, uv_scale=2.0, height_grad=False)
    mound(A, heap, 0.0, -0.12, 1.0, 0.85, n=14, rings=4, seed=2.0)
    fs = A.faces_of([heap["id"]])
    bmesh.ops.transform(A.bm, matrix=T((0, -0.12, 0)) @ Sc(1.35, 0.62, 1.0) @ T((0, 0.12, 0)),
                        verts=list({v for f in fs for v in f.verts}))
    cards = []
    for i, ang in enumerate((-36, -18, 0, 18, 36)):
        cd = gold_part(A, "brightgold", seed=10 + i, streak=0.15, sheen=0.2, jitter=0.04, uv_scale=1.5)
        y = -0.24 + 0.075 * i
        M = T((0.0, y, 0.86)) @ Ry(ang)
        obox(A, cd, (0, 0, 0.75), (1.3, 0.07, 1.9), Matrix.Identity(4), c=0.025)
        fs = A.faces_of([cd["id"]])
        bmesh.ops.transform(A.bm, matrix=M, verts=list({v for f in fs for v in f.verts}))
        R3 = M.to_3x3()
        A.stamp("cardback", M @ Vector((0, 0.035, 0.75)), R3 @ Vector((0, 1, 0)), R3 @ Vector((0, 0, 1)), 1.0,
                pids={cd["id"]}, depth=0.03, facing=0.8, pw=0.5, ph=0.8, sun=0.78, gclass=0)
        A.stamp("cardback", M @ Vector((0, -0.035, 0.75)), R3 @ Vector((0, -1, 0)), R3 @ Vector((0, 0, 1)), 1.0,
                pids={cd["id"]}, depth=0.03, facing=0.8, pw=0.5, ph=0.8, sun=0.55, panel="#D29A2A",
                line="#FFE89A", sun_c="#F2BE38", sun_rim="#7A4A12", gclass=2)
        cards.append(cd)
    die(A, (-0.78, 0.86, 0.55), 1.1, 18, {"top": 5, "front": 3, "right": 1, "left": 6, "back": 4}, seed=30)
    die(A, (0.72, 0.92, 0.5), 1.0, -27, {"top": 3, "front": 2, "right": 6, "left": 1, "back": 5}, seed=31)
    stk = A.part("brightgold", uv="prim", pattern="coin", coin_t=0.055, h0=0.0, center=(1.42, 0.35, 0.0),
                 axis=(0, 0, 1), R=0.17, edge_light=0.6, top_light=0.4, jitter=0.0, smooth_angle=70.0)
    A.lathe(stk, [(0.17, 0.0), (0.17, 0.33)], n=12, center=(1.42, 0.35), cap_bottom=False, cap_top=True)
    A.extra["points"] = {}

    return A

# ----------------------------------------------------------------- throne


def build_Throne_Sun():
    A = asset_for("Throne_Sun")
    s1 = sand_part(A, blocks=(1.0, 0.45), seed=1)
    box(A, s1, (-2.5, -2.0, 0), (2.5, 2.0, 0.45), c=0.06, skip=("bottom",))
    s2 = sand_part(A, blocks=(1.0, 0.45), block_z0=0.45, seed=2)
    box(A, s2, (-2.1, -1.95, 0.45), (2.1, 1.3, 0.9), c=0.06, skip=("bottom",))
    trim = gold_part(A, "hgold", seed=3)
    for sx in (-1, 1):
        box(A, trim, (sx * 0.8, 1.92, 0.37), (sx * 2.53, 2.05, 0.49), c=0.02)
        box(A, trim, (sx * 0.8, 1.22, 0.82), (sx * 2.13, 1.35, 0.94), c=0.02)
    run = A.part("lapis", pattern="cloth", edge_light=0.35, top_light=0.25, jitter=0.0, fold_light=0.0,
                 fold_dark=0.0, ao_floor=0.6, seed=4)
    outer = [(2.07, 0.0), (2.07, 0.51), (1.37, 0.51), (1.37, 0.96), (0.5, 0.96)]
    inner = [(0.5, 0.91), (1.32, 0.91), (1.32, 0.46), (2.02, 0.46), (2.02, 0.0)]
    A.prism(run, [(-0.78, y, z) for y, z in outer + inner], (1.56, 0, 0), c=0.0)
    seat = gold_part(A, "hgold", seed=5)
    box(A, seat, (-1.25, -0.9, 0.9), (1.25, 0.75, 1.85), c=0.06, skip=("bottom",))
    cush = A.part("lapis", pattern="cloth", edge_light=0.45, top_light=0.3, jitter=0.0, fold_light=0.1,
                  fold_dark=0.1, seed=6)
    box(A, cush, (-1.05, -0.55, 1.85), (1.05, 0.72, 2.22), c=0.12, skip=("bottom",))
    arms = []
    for sx in (-1, 1):
        arm = gold_part(A, "hgold", seed=7 + sx)
        arms.append(arm)
        box(A, arm, (sx * 1.2, -0.95, 0.9), (sx * 1.72, 0.82, 2.6), c=0.06, skip=("bottom",))
        capa = gold_part(A, "brightgold", seed=9 + sx)
        box(A, capa, (sx * 1.14, -1.0, 2.6), (sx * 1.8, 0.92, 2.76), c=0.04)
        ball = gold_part(A, "brightgold", uv="prim", smooth_angle=70.0, seed=11 + sx)
        A.lathe(ball, [(0.0, 2.74), (0.14, 2.8), (0.18, 2.93), (0.12, 3.05), (0.0, 3.09)], n=10,
                center=(sx * 1.47, 0.72))
    back = gold_part(A, "hgold", seed=13)
    box(A, back, (-1.3, -0.98, 1.85), (1.3, -0.5, 5.05), c=0.06)
    bcush = A.part("lapis", pattern="cloth", edge_light=0.45, top_light=0.2, jitter=0.0, fold_light=0.1,
                   fold_dark=0.1, seed=14)
    box(A, bcush, (-0.98, -0.55, 2.22), (0.98, -0.32, 4.65), c=0.08, skip=("front",))
    # the crest: gold sun disc, eleven rays fanned behind it, lapis-feathered wings
    C = Vector((0, 0, 5.62))
    disc = gold_part(A, "brightgold", uv="prim", smooth_angle=50.0, streak=0.2, seed=15)
    A.lathe(disc, [(0.0, 0.0), (0.66, 0.0), (0.74, 0.06), (0.74, 0.16), (0.6, 0.24), (0.38, 0.3), (0.0, 0.34)], n=20,
            matrix=T((0, -0.76, C.z)) @ Z2Y)
    rays = gold_part(A, "brightgold", seed=16, streak=0.0)
    for k in range(8):                         # the zone's 8-ray sun (the lower rays hide in the back)
        a = math.radians(22.5 + 45 * k)
        L = 1.6 if k in (0, 7) else 1.3
        d = Vector((math.sin(a), 0, math.cos(a)))
        pp = Vector((math.cos(a), 0, -math.sin(a)))
        base = C + d * 0.5
        tri = [base + pp * 0.27, C + d * L, base - pp * 0.27]
        A.prism(rays, [(p.x, -1.0, p.z) for p in tri], (0, 0.14, 0), c=0.02)
    wings = []
    for sx in (-1, 1):
        wg = gold_part(A, "hgold", seed=17 + sx, streak=0.1)
        wings.append(wg)
        poly = [(0.62, 5.8), (1.25, 6.02), (2.05, 6.3), (1.96, 5.96), (1.64, 5.6), (1.16, 5.33), (0.62, 5.28)]
        poly = [(x * 1.2, 5.6 + (z - 5.6) * 1.2) for x, z in poly]
        A.prism(wg, [(sx * x, -0.84, z) for x, z in poly], (0, 0.18, 0), c=0.025, front_only=False)
    A.stamp("sun8", (0, 0.75, 1.38), (0, 1, 0), (0, 0, 1), 0.78, pids={seat["id"]}, depth=0.05, facing=0.8,
            color=BGOLD_HEX, rim="#6B4508", rim_w=0.022, core="#FFE58A", gclass=2)
    A.extra["points"] = {"SeatPoint": (0.0, 0.08, 2.22)}

    def paint_fn(asset, ctx):
        P, FN, pid = ctx["P"], ctx["FN"], ctx["pid"]
        x, z = P[:, 0], P[:, 2]
        e = max(0.015, Q.AA_STUD)
        for part, z0, z1 in ((s1, 0.08, 0.37), (s2, 0.53, 0.82)):
            m = (pid == part["id"]) & (np.abs(FN[:, 2]) < 0.5)
            paint_frieze(ctx, m, face_u(P, FN), z0, z1, "sand", period=0.36)
        # the crest disc: a gold dome inside a lapis ring
        md = (pid == disc["id"]) & (FN[:, 1] > 0.3)
        rd = np.hypot(x, z - C.z)
        over(ctx, Q.smooth(-e, e, rd - 0.47) * Q.smooth(-e, e, 0.6 - rd) * md, LAPIS_HEX, "brightgold", 0)
        # runner: gold border stripes
        mr = pid == run["id"]
        border = Q.smooth(-e, e, np.abs(x) - 0.6) * Q.smooth(-e, e, 0.7 - np.abs(x))
        over(ctx, border * mr, BGOLD_HEX, "lapis", 2)
        # lapis panels framed in gold: seat front, arm outer sides, back slab back
        ms = (pid == seat["id"]) & (FN[:, 1] > 0.7)
        pan = Q.smooth(-e, e, 0.95 - np.abs(x)) * Q.smooth(-e, e, z - 1.05) * Q.smooth(-e, e, 1.7 - z)
        over(ctx, pan * ms, LAPIS_HEX, "hgold", 0)
        for arm in arms:
            ma = (pid == arm["id"]) & (np.abs(FN[:, 0]) > 0.7)
            pa = Q.smooth(-e, e, 0.72 - np.abs(P[:, 1] + 0.06)) * Q.smooth(-e, e, z - 1.1) * Q.smooth(-e, e, 2.4 - z)
            over(ctx, pa * ma, LAPIS_HEX, "hgold", 0)
        mb = (pid == back["id"]) & (FN[:, 1] < -0.7)
        pb = Q.smooth(-e, e, 1.05 - np.abs(x)) * Q.smooth(-e, e, z - 2.1) * Q.smooth(-e, e, 4.8 - z)
        over(ctx, pb * mb, LAPIS_HEX, "hgold", 0)
        # wings: lapis feathers between gold ribs
        for wg in wings:
            mw = (pid == wg["id"]) & (np.abs(FN[:, 1]) > 0.7)
            f = np.mod(np.abs(x) / 0.29, 1.0)
            feather = Q.smooth(0.12, 0.2, f) * (1 - Q.smooth(0.8, 0.88, f)) * Q.smooth(-e, e, np.abs(x) - 1.0)
            over(ctx, feather * mw, LAPIS_HEX, "hgold", 0)
        # back cushion: a gold piping line inside the edge
        mc = pid == bcush["id"]
        pip = Q.smooth(-e, e, np.abs(x) - 0.8) * Q.smooth(-e, e, 0.86 - np.abs(x))
        pip = np.maximum(pip, Q.smooth(-e, e, z - 4.42) * Q.smooth(-e, e, 4.48 - z))
        over(ctx, pip * mc * (FN[:, 1] > 0.5), BGOLD_HEX, "lapis", 2)
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- brazier


def build_Torch_Brass():
    A = asset_for("Torch_Brass")
    base = gold_part(A, "hgold", seed=1)
    box(A, base, (-0.7, -0.7, 0), (0.7, 0.7, 0.24), c=0.055, skip=("bottom",))
    stem = gold_part(A, "hgold", uv="prim", smooth_angle=60.0, seed=2)
    A.lathe(stem, [(0.55, 0.23), (0.52, 0.32), (0.38, 0.44), (0.3, 0.62), (0.27, 1.3), (0.38, 1.4), (0.38, 1.54),
                   (0.27, 1.64), (0.27, 1.86), (0.4, 1.96), (0.46, 2.06), (0.3, 2.12)], n=10, cap_bottom=False,
            cap_top=False)
    bowl = gold_part(A, "hgold", uv="prim", smooth_angle=55.0, seed=3)
    A.lathe(bowl, [(0.25, 2.08), (0.5, 2.12), (0.72, 2.26), (0.85, 2.48), (0.88, 2.72), (0.93, 2.8), (0.93, 2.92),
                   (0.81, 2.95), (0.76, 2.84)], n=14, cap_bottom=False, cap_top=False)
    coal = A.part("coal", uv="prim", pattern="stone", edge_light=0.15, top_light=0.1, jitter=0.0, ao_floor=0.7,
                  smooth_angle=70.0, height_grad=False)
    A.lathe(coal, [(0.78, 2.78), (0.54, 2.88), (0.24, 2.95), (0.0, 2.97)], n=14, cap_bottom=False)
    for k in range(4):
        a = math.pi / 2 + k * math.pi / 2
        n_ = Vector((math.cos(a), math.sin(a), -0.55)).normalized()
        p = Vector((math.cos(a) * 0.8, math.sin(a) * 0.8, 2.33))
        A.stamp("gem", tuple(p), tuple(n_), (0, 0, 1), 0.2, pids={bowl["id"]}, depth=0.06, facing=0.5, gclass=0)
    A.extra["points"] = {"FirePoint": (0.0, 0.0, 2.97)}

    def paint_fn(asset, ctx):
        P, pid = ctx["P"], ctx["pid"]
        mb = pid == bowl["id"]
        ang = np.arctan2(P[:, 1], P[:, 0])
        paint_frieze(ctx, mb, ang * 0.9, 2.42, 2.76, "hgold", period=0.34, lines=0.04)
        mc = pid == coal["id"]
        r = np.hypot(P[:, 0], P[:, 1])
        n1 = Q.fbm(P * 5.0 + 3.0, 3)
        crack = 1 - Q.smooth(0.02, 0.07, np.abs(n1 - 0.5))
        glow = np.clip(crack * 0.9 + (1 - Q.smooth(0.0, 0.55, r)) * 0.45, 0, 1)
        col = ctx["col"]
        ember = np.tile(Q.lin("#FF8A2A"), (len(col), 1))
        col[:] = Q._mix(col, ember, glow * mc)
        hot = np.tile(Q.lin("#FFD27A"), (len(col), 1))
        col[:] = Q._mix(col, hot, (1 - Q.smooth(0.0, 0.25, r)) * 0.6 * mc)
        ctx["cls"][(glow > 0.4) & mc] = 0
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- set pipeline


def pivot_shift(A):
    ob = A.obj
    lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
    c = [(lo[i] + hi[i]) / 2 for i in range(3)]
    return Vector((-c[0], -c[1], -lo[2]))


def shared_material(path, name="M_HelionRooms"):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bs = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.name = "atlas"
    img = bpy.data.images.load(path, check_existing=False)
    img.colorspace_settings.name = "sRGB"
    tx.image = img
    nt.links.new(tx.outputs["Color"], bs.inputs["Base Color"])
    nt.links.new(bs.outputs["BSDF"], out.inputs["Surface"])
    bs.inputs["Roughness"].default_value = 0.78
    m.use_backface_culling = True
    return m


def save_png(srgb, path):
    """srgb: (H, W, 3) display-encoded floats; bottom-up rows (Blender's pixel order)."""
    h, w = srgb.shape[:2]
    img = bpy.data.images.new(os.path.basename(path)[:-4], w, h, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    rgba = np.concatenate([srgb, np.ones((h, w, 1))], axis=2).astype(np.float32)
    img.pixels.foreach_set(rgba.ravel())
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)

# ----------------------------------------------------------------- review renders


def _mat(name, hexc, rough=0.9):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*Q.lin(hexc), 1)
    b.inputs["Roughness"].default_value = rough
    return m


def brick_mat(name, c1, c2, mortar, w, h, msize, axes="xz"):
    """World-aligned sandstone blocks (review stand-in for the room walls and floors)."""
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Position"], sep.inputs["Vector"])
    com = nt.nodes.new("ShaderNodeCombineXYZ")
    nt.links.new(sep.outputs[axes[0].upper()], com.inputs["X"])
    nt.links.new(sep.outputs[axes[1].upper()], com.inputs["Y"])
    br = nt.nodes.new("ShaderNodeTexBrick")
    nt.links.new(com.outputs["Vector"], br.inputs["Vector"])
    br.inputs["Color1"].default_value = (*Q.lin(c1), 1)
    br.inputs["Color2"].default_value = (*Q.lin(c2), 1)
    br.inputs["Mortar"].default_value = (*Q.lin(mortar), 1)
    br.inputs["Scale"].default_value = 1.0
    br.inputs["Mortar Size"].default_value = msize
    br.inputs["Brick Width"].default_value = w
    br.inputs["Row Height"].default_value = h
    nt.links.new(br.outputs["Color"], bs.inputs["Base Color"])
    bs.inputs["Roughness"].default_value = 0.92
    return m


def stage_world():
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    try:
        sc.eevee.taa_render_samples = 32
    except Exception:
        pass
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    w = sc.world or bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (*Q.lin("#5E5468"), 1)
    bg.inputs["Strength"].default_value = 1.0
    # warm key from the upper LEFT FRONT (the side the painted folds assume), cool fill
    # key 2.0, not the decor kit's 3.2: at 3.2 the lit faces render ~2x their albedo and
    # the golds read cream; 2.0 keeps the painted colours near what the concepts show
    for nm, en, rot, col in (("_sun", 2.0, (42, 0, 215), (1.0, 0.92, 0.8)),
                             ("_fill", 0.6, (60, 0, 150), (0.72, 0.8, 1.0))):
        if nm in bpy.data.objects:
            continue
        L = bpy.data.lights.new(nm, "SUN")
        L.energy = en
        L.color = col
        L.angle = math.radians(8)
        o = bpy.data.objects.new(nm, L)
        sc.collection.objects.link(o)
        o.rotation_euler = tuple(math.radians(a) for a in rot)


def make_plane(name, size, loc, rot, mat):
    bpy.ops.mesh.primitive_plane_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = (size[0], size[1], 1)
    o.data.materials.append(mat)
    return o


def render_prop(A, path, res=640):
    """Three tiles: three-quarter front (the room view), straight front, three-quarter back."""
    sc = bpy.context.scene
    ob = A.obj
    stage_world()
    lo = Vector([min(v.co[i] for v in ob.data.vertices) for i in range(3)])
    hi = Vector([max(v.co[i] for v in ob.data.vertices) for i in range(3)])
    c = (lo + hi) / 2
    ext = hi - lo
    big = max(ext) + 4.0
    props = [make_plane("_bd", (big * 3, big * 3), (c.x, c.y, -0.004), (0, 0, 0),
                        brick_mat("_pavers", "#C9A06A", "#BF9560", "#8E6A40", 4.0, 4.0, 0.04, axes="xy")),
             make_plane("_bd2", (big * 3, big * 2), (c.x, lo.y - 2.0, c.z + big * 0.5), (math.radians(90), 0, 0),
                        brick_mat("_wall", "#D9AE6A", "#CFA25F", "#9C7344", 2.0, 1.0, 0.04))]
    for o in sc.objects:
        if o.type == "MESH" and o not in props:
            o.hide_render = o is not ob
    cam_d = bpy.data.cameras.new("_cam")
    cam_d.lens = 50
    cam = bpy.data.objects.new("_cam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_x = sc.render.resolution_y = res
    rad = ext.length / 2 * 1.12
    tiles = []
    tmp = os.path.join(os.path.dirname(path), "_tmp_%d.png" % os.getpid())
    for az, el in ((58, 26), (90, 12), (210, 24)):
        props[1].hide_render = az > 180            # the back tile looks from behind the wall
        dist = rad / math.tan(math.radians(36) / 2) * 1.06
        a, e = math.radians(az), math.radians(el)
        cam.location = c + Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) * dist
        cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(tmp, check_existing=False)
        tiles.append(Q._img_to_np(im)[..., :3].copy())
        bpy.data.images.remove(im)
    os.remove(tmp)
    sheet = np.concatenate(tiles, axis=1)
    save_png(sheet, path)
    bpy.data.objects.remove(cam)
    for o in props:
        bpy.data.objects.remove(o)
    for o in sc.objects:
        o.hide_render = False


def to_roblox(v):
    return [round(v[0], 4) + 0.0, round(v[2], 4) + 0.0, round(-v[1], 4) + 0.0]


def build_set(names):
    t0 = time.time()
    gam.reset()
    assets = []
    for n in names:
        A = globals()["build_" + n]()
        A.build_object()
        A.rep0 = gam.mesh_report(A.obj)
        assets.append(A)
        print("BUILT", n, A.rep0)
    dens1 = Q.pack_shared(assets, margin=float(os.environ.get("HR_MARGIN", "0.0025")))
    atlas = np.zeros((ATLAS, ATLAS, 3))
    hit_all = np.zeros((ATLAS, ATLAS), bool)
    cmap = np.zeros((ATLAS, ATLAS), np.int32)
    stats = {}
    for i, A in enumerate(assets):
        A.texel = 1.0 / max(dens1[A.name] * ATLAS, 1e-6)      # studs per texel
        Q.AA_STUD = max(0.012, 0.6 * A.texel)
        ras = Q.rasterise(A.obj, ATLAS)
        ft = Q.face_tables(A.obj)
        with Q.solo(A.obj):
            ao, _ = Q.bake_ao(A.obj, ATLAS)
            ed = Q.bake_edges(A.obj, ATLAS)
        rgb, hit, cm = Q.paint(A, ras, ft, ao, ed, A.extra.get("paint_fn"))
        clash = int((hit & hit_all).sum())
        atlas[hit] = rgb[hit]
        cmap[hit] = cm[hit]
        hit_all |= hit
        stats[A.name] = dict(texels=int(hit.sum()), self_overlap_texels=ras["overlap"], clash_texels=clash,
                             density=round(dens1[A.name] * ATLAS, 1))
        print("PAINTED", A.name, stats[A.name])
    raw_srgb = Q.l2s(Q.dilate(atlas, hit_all, 1024))
    graded = G.grade(Q.l2s(atlas), cmap)
    studio_srgb = Q.dilate(graded, hit_all, 1024)
    save_png(raw_srgb, ATLAS_RAW)
    save_png(studio_srgb, ATLAS_STUDIO)
    cfill = G.fill_classes(cmap, hit_all, 1024)
    save_png(np.repeat((cfill[..., None] * 60.0 + (hit_all[..., None] * 15.0)) / 255.0, 3, axis=2), ATLAS_CLASS)
    mat = shared_material(ATLAS_RAW)
    for A in assets:
        Q.triangulate(A.obj)
        A.obj.data.materials.clear()
        A.obj.data.materials.append(mat)
        A.shift = pivot_shift(A)
        A.obj.data.transform(T(A.shift))
        A.obj.data.update()
    if "--norender" not in sys.argv:
        for A in assets:
            render_prop(A, os.path.join(KIT, "renders", A.name + ".png"))
    mat.node_tree.nodes["atlas"].image = bpy.data.images.load(ATLAS_STUDIO, check_existing=False)
    reports = []
    for A in assets:
        outdir = os.path.join(KIT, A.name)
        os.makedirs(outdir, exist_ok=True)
        ob = A.obj
        tris = gam.tris(ob)
        lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
        hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
        dims = [round(hi[i] - lo[i], 3) for i in range(3)]
        uvs = np.zeros(len(ob.data.loops) * 2)
        ob.data.uv_layers["UVMap"].data.foreach_get("uv", uvs)
        files = Q.export_all(A, outdir)
        rep = dict(
            name=A.name, pivot=A.pivot, tris=tris, budget=A.budget, under_budget=tris <= A.budget,
            dims_blender_xyz=dims, target_dims_blender_xyz=A.dims,
            dims_ratio=[round(d / t, 2) for d, t in zip(dims, A.dims)],
            size_roblox_xyz=[dims[0], dims[2], dims[1]],
            bbox_min_blender=[round(x, 4) for x in lo], bbox_max_blender=[round(x, 4) for x in hi],
            atlas="atlas/HelionRooms_atlas_studio.png", atlas_render="atlas/HelionRooms_atlas.png",
            atlas_size=ATLAS, texel_density_px_per_stud=stats[A.name]["density"],
            atlas_texels=stats[A.name]["texels"], uv_self_overlap_texels=stats[A.name]["self_overlap_texels"],
            uv_clash_texels_with_other_props=stats[A.name]["clash_texels"],
            uv_in_range=bool(uvs.min() >= 0 and uvs.max() <= 1),
            mesh_report_quads=A.rep0, materials=len(ob.data.materials),
            render="renders/%s.png" % A.name,
            files={k: os.path.relpath(v, KIT).replace("\\", "/") for k, v in files.items()},
            notes=A.notes, what=BRIEFS[A.name]["what"],
            points_blender={k: [round(x, 4) for x in (Vector(p) + A.shift)]
                            for k, p in A.extra.get("points", {}).items()},
        )
        with open(os.path.join(outdir, "build_report.json"), "w") as f:
            json.dump(rep, f, indent=2)
        reports.append(rep)
        print("HELION_ROOMS_REPORT " + json.dumps(dict(name=A.name, tris=tris, budget=A.budget, dims=dims,
                                                       target=A.dims, density=rep["texel_density_px_per_stud"])))
    os.makedirs(os.path.join(KIT, "_qa"), exist_ok=True)
    with open(os.path.join(KIT, "_qa", "build_set.json"), "w") as f:
        json.dump(dict(seconds=round(time.time() - t0, 1), atlas=ATLAS, stats=stats,
                       atlas_coverage=round(float(hit_all.mean()), 4)), f, indent=2)
    print("SET_DONE %.1fs coverage %.3f" % (time.time() - t0, hit_all.mean()))
    return reports


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = [a for a in argv if not a.startswith("--")]
    build_set(names or NAMES)
