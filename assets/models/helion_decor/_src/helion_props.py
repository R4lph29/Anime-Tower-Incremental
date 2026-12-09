"""helion_props.py -- the zone 2 "Helion Sands" WALL AND TOWER DECOR set: columns,
banners, brass lanterns, clay jars, the cat statue, the scarab relief, the winged sun
disk, the wall niche and the scattered "life" (sand drift, sand trickle, small cacti).
docs/design/zone2-helion-sands.md sections 2, 3, 5; docs/reference/decor-direction.md.

    blender -b --factory-startup -t 6 -P helion_props.py            (whole set)

The direct counterpart of assets/models/quais_decor/_src/decor_props.py (same
pipeline, copied, not imported): the whole set is built in ONE Blender process
because it shares ONE texture atlas (one image upload): build every mesh, pack every
prop's UV islands into one square, bake and paint each prop into its own texels,
pre-grade the atlas for the place, render each prop, export each prop.

Look: chunky, chamfered, flat colour areas with painted edges and AO, like the
Quais props. Motifs are our own: the winged sun disk, the 8-ray sun, the scarab,
the lapis and gold triangle frieze, papyrus. Sizes are studs (1 Blender unit =
1 stud). Blender +Y is every prop's front (Roblox -Z). Pivots: see helion_lib.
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
ATLAS_RAW = os.path.join(KIT, "atlas", "HelionDecor_atlas.png")
ATLAS_STUDIO = os.path.join(KIT, "atlas", "HelionDecor_atlas_studio.png")
ATLAS_CLASS = os.path.join(KIT, "atlas", "HelionDecor_gradeclass.png")

T = Matrix.Translation


def Rx(d):
    return Matrix.Rotation(math.radians(d), 4, "X")


def Ry(d):
    return Matrix.Rotation(math.radians(d), 4, "Y")


def Rz(d):
    return Matrix.Rotation(math.radians(d), 4, "Z")


def Dg(sx, sy, sz):
    return Matrix.Diagonal((sx, sy, sz, 1.0))


Z2Y = Rx(-90)          # lathe axis +Z -> +Y (out of the wall)
Z2X = Ry(90)           # lathe axis +Z -> +X (along the wall)

SAND, SHADE, LAPIS, CLOTH, GOLD = "#E2B86A", "#C99558", "#1F7A78", "#1D6470", "#D4A537"
CARVE = "#A8682F"      # carved lines in sandstone (the brief's shaded sandstone, one step darker)
LINE = "#5E3A16"       # dark painted lines on clay and gold

# ----------------------------------------------------------------- briefs (stage 0)
# dims: the brief's size in studs ('about'), Blender axes (x width, y depth out of the wall
# or front-back, z height); depth where the brief gives none is the design value

BRIEFS = {
    "Column_Papyrus": dict(
        what="Papyrus column, 12 studs: room colonnades, both sides of a tower doorway (design section 3).",
        dims=[2.0, 2.0, 12.0], budget=1500, pivot="floor",
        style="sandstone plinth with a lapis triangle frieze, gold step ring, round shaft with a carved papyrus "
              "motif and a lapis triangle band at each end, gold-lapis-gold neck rings, bell capital with lapis "
              "petals outlined in gold, square abacus"),
    "Column_Papyrus_Short": dict(
        what="The same column 4 studs shorter (8 studs): low rooms, door frames, half levels.",
        dims=[2.0, 2.0, 8.0], budget=1500, pivot="floor",
        style="as Column_Papyrus, shorter shaft"),
    "Banner_SunDisk": dict(
        what="Lapis banner hung on a wall bay between two pilasters (one story group per bay); zone 1 Banner_Wall.",
        dims=[3.0, 0.5, 7.0], budget=1500, pivot="wall",
        style="lapis cloth with a slight wave, gold border and inner line, our own winged sun disk in gold, "
              "gold and lapis fringe teeth along the V, gold tassel, gold rod with spear finials on two hooks"),
    "WallLantern_Brass": dict(
        what="Warm brass wall lantern, one on each side of a bay (rule 41); zone 1 WallLantern.",
        dims=[1.5, 1.6, 2.5], budget=1500, pivot="wall",
        style="brass back plate and a swan-neck arm with a curled tip, a wide hexagonal lantern, warm glass #FFCF82, gold dome "
              "knob and drop, darker brass frame"),
    "HangingLantern_Brass": dict(
        what="Brass lantern on a short chain over the play zone (2 to 4 per room); zone 1 HangingLantern.",
        dims=[1.5, 1.5, 4.0], budget=1500, pivot="ceiling",
        style="gold ceiling rose, 4 brass chain links, the same hexagonal lantern a little bigger"),
    "Jar_Clay_A": dict(
        what="Clay amphora with two handles: niches, wall feet, room corners (zone 2 'Jar_Clay', shape A).",
        dims=[1.3, 1.2, 1.9], budget=800, pivot="floor",
        style="terracotta #C8693A, gold band with lapis triangles on the shoulder, a lapis line low on the belly"),
    "Jar_Clay_B": dict(
        what="Tall clay jar, no handles (shape B).",
        dims=[1.0, 1.0, 1.5], budget=800, pivot="floor",
        style="terracotta, gold band with lapis triangles under the shoulder, a gold line low"),
    "Jar_Clay_C": dict(
        what="Small round pot (shape C), the light one of the three.",
        dims=[1.2, 1.2, 1.2], budget=800, pivot="floor",
        style="ochre clay, a wide gold band with lapis triangles round the belly, a lapis line under the neck"),
    "CatStatue": dict(
        what="Sitting cat statue on a small plinth, for the niches (design section 3).",
        dims=[1.5, 1.3, 3.0], budget=1500, pivot="floor",
        style="stylised, original: sandstone cat with tall ears and closed smiling eyes, gold collar with a teal "
              "gem, tail round the paws, plinth with a lapis triangle frieze"),
    "ScarabRelief": dict(
        what="Octagonal sandstone wall plaque with a gold winged scarab (tower walls, between banners).",
        dims=[3.0, 0.6, 3.0], budget=1500, pivot="wall",
        style="sandstone octagon with a raised border and a recessed field, painted cracks; gold scarab with lapis "
              "feathered wings outlined in gold, six gold legs, the front pair curving up round the head"),
    "WingedSunDisk": dict(
        what="Winged sun disk over doorways and on board tops (design section 3: door frames).",
        dims=[8.0, 0.6, 2.0], budget=1500, pivot="wall",
        style="domed gold disk in a gold ring, two wings with lapis feathers in three rows, gold coverts, gold "
              "separators and outline, feather tips scalloped, tips rising"),
    "WallNiche": dict(
        what="Arched niche frame that sits proud of a wall and hosts a jar or the cat.",
        dims=[3.0, 1.5, 4.0], budget=1500, pivot="wall",
        style="sandstone frame with a round arch, a ledge sill and a cornice with a lapis triangle frieze; the "
              "inside is warm and lit"),
    "SandDrift": dict(
        what="A small pile of sand at a wall foot or in a corner (the scattered life of zone 2).",
        dims=[2.6, 1.1, 0.55], budget=300, pivot="floor",
        style="pale sand with ripples, heaped against the wall (back edge), two fallen sandstone chips"),
    "SandTrickle": dict(
        what="A thin fall of sand from a crack in a wall joint, with a small pile at its foot.",
        dims=[1.2, 0.9, 3.0], budget=300, pivot="wall",
        style="dark crack, a sand lip under it, a light streaked sand stream, a half cone of sand on the floor"),
    "Cactus_Small": dict(
        what="Three tiny stylised cacti in a sand mound, near corners, landings and wall feet.",
        dims=[1.2, 0.9, 1.15], budget=300, pivot="floor",
        style="green ribbed cacti with pale spine dots, one with two arms, a barrel cactus with a pink bud, a tiny "
              "one; sand mound"),
}
NAMES = list(BRIEFS)

# texel-density weight per prop before the shared pack: the small props seen up close
# (jars, the cat, lanterns) get more texels, the 12-stud columns and the niche's big plain
# faces fewer. The pack keeps one uniform scale, so the weight is the density ratio.
UV_WEIGHT = {
    "Column_Papyrus": 0.8, "Column_Papyrus_Short": 0.8, "WallNiche": 0.8, "Banner_SunDisk": 1.45,
    "WallLantern_Brass": 1.25, "HangingLantern_Brass": 1.2, "Jar_Clay_A": 1.4, "Jar_Clay_B": 1.4,
    "Jar_Clay_C": 1.4, "CatStatue": 1.35, "ScarabRelief": 1.15, "WingedSunDisk": 1.1, "SandDrift": 1.0,
    "SandTrickle": 1.2, "Cactus_Small": 1.3,
}


def asset_for(name):
    b = BRIEFS[name]
    return Q.Asset(name, b["budget"], b["dims"], notes=b["style"], pivot=b["pivot"])

# ----------------------------------------------------------------- part helpers


def sand_part(A, uv="planar", style="sandstone", **kw):
    d = dict(pattern="sandstone", edge_light=0.5, top_light=0.25, jitter=0.0, ao_floor=0.5)
    d.update(kw)
    return A.part(style, uv=uv, **d)


def gold_part(A, uv="prim", **kw):
    d = dict(pattern="metal", streak=0.4, edge_light=0.9, top_light=0.45, jitter=0.0, ao_floor=0.42)
    d.update(kw)
    return A.part("gold", uv=uv, **d)


def brass_part(A, uv="prim", **kw):
    d = dict(pattern="metal", streak=0.3, edge_light=0.8, top_light=0.35, jitter=0.0, ao_floor=0.55)
    d.update(kw)
    return A.part("brass", uv=uv, **d)


def lapis_part(A, uv="prim", **kw):
    d = dict(pattern="metal", edge_light=0.45, top_light=0.3, jitter=0.0, ao_floor=0.55)
    d.update(kw)
    return A.part("lapis", uv=uv, **d)


def verts_of(fs):
    return list({v for f in fs for v in f.verts})


def sphere_prof(r, rings=5, lo=-1.0, hi=1.0):
    """(r, z) profile of a sphere of radius r from latitude lo to hi (sin units)."""
    out = []
    a0, a1 = math.asin(lo), math.asin(hi)
    for i in range(rings + 1):
        a = a0 + (a1 - a0) * i / rings
        rr = r * math.cos(a)
        out.append((0.0 if rr < 1e-4 else rr, r * math.sin(a)))
    return out


def loop_tube(A, part, pts, plane_n, r, n=4):
    """Closed tube round a PLANAR loop (chain links, rings): the cross-section frame is
    built from the loop's plane, so the seam closes exactly (no drift, no twist)."""
    bm = A.bm
    P = [Vector(p) for p in pts]
    m = len(P)
    Pn = Vector(plane_n).normalized()
    rings = []
    for i in range(m):
        t = (P[(i + 1) % m] - P[i - 1]).normalized()
        side = Pn.cross(t).normalized()
        rings.append([bm.verts.new(P[i] + (side * math.cos(a) + Pn * math.sin(a)) * r)
                      for a in (2 * math.pi * k / n + math.pi / n for k in range(n))])
    dist = [0.0]
    for i in range(m):
        dist.append(dist[-1] + (P[(i + 1) % m] - P[i]).length)
    circ = 2 * math.pi * r
    for i in range(m):
        i1 = (i + 1) % m
        mid = (P[i] + P[i1]) / 2
        for k in range(n):
            j = (k + 1) % n
            u0, u1 = circ * k / n, circ * (k + 1) / n
            gam._face(bm, [rings[i][k], rings[i][j], rings[i1][j], rings[i1][k]], ("from", mid),
                      [(u0, dist[i]), (u1, dist[i]), (u1, dist[i + 1]), (u0, dist[i + 1])])
    part.setdefault("circ", circ)
    return A.claim(part)


def stadium(L, W, nend=4):
    """Centre line of a chain link in the local (a, z) plane, length L, width W."""
    rc = W / 2.0
    hl = L / 2.0 - rc
    pts = []
    for k in range(nend + 1):
        a = math.pi * k / nend
        pts.append((rc * math.cos(a), hl + rc * math.sin(a)))
    for k in range(nend + 1):
        a = math.pi + math.pi * k / nend
        pts.append((rc * math.cos(a), -hl + rc * math.sin(a)))
    out = []
    for p in pts:
        if not out or (abs(out[-1][0] - p[0]) + abs(out[-1][1] - p[1])) > 1e-6:
            out.append(p)
    return out


def flatten_to_wall(A, fs=None):
    vs = verts_of(fs) if fs is not None else A.bm.verts
    for v in vs:
        if v.co.y < 0.0:
            v.co.y = 0.0


def prism_edges(A, part, poly, offset, c, edge_ok=None, skip_back=True):
    """bm_prism with a FILTERED front chamfer (edge_ok(edge) -> bool) and the back cap
    (the face turned against `offset`, i.e. on the wall) removed."""
    fs = gam.bm_prism(A.bm, poly, offset)
    off = Vector(offset).normalized()
    if c > 0:
        es = set()
        for f in fs:
            if f.normal.dot(off) > 0.9:
                es |= set(f.edges)
        if edge_ok:
            es = {e for e in es if edge_ok(e)}
        A.chamfer(list(es), c)
    if skip_back:
        back = [f for f in A.bm.faces if f[A.L_pid] == 0 and f.normal.dot(off) < -0.9]
        bmesh.ops.delete(A.bm, geom=back, context="FACES_ONLY")
    return A.claim(part)

# ----------------------------------------------------------------- paint helpers (extra_fn)


def _lum(c):
    return c @ np.array([0.2126, 0.7152, 0.0722])


def repaint(ctx, sel, alpha, hexc, base_hex, gclass=None):
    """Recolour texels `sel` toward hexc with weight alpha (one value per selected texel),
    keeping the painted shading: the new colour is scaled by lum(current) / lum(part base),
    so AO folds, painted edges and cloth folds carry over onto the new colour."""
    col, cls = ctx["col"], ctx["cls"]
    if not np.any(sel):
        return
    cur = col[sel]
    f = np.clip(_lum(cur) / max(float(_lum(Q.lin(base_hex))), 1e-4), 0.5, 1.4)[:, None]
    tgt = np.tile(Q.lin(hexc), (len(cur), 1)) * f
    a = np.clip(np.asarray(alpha, dtype=np.float64), 0, 1)
    col[sel] = Q._mix(cur, tgt, a)
    if gclass is not None:
        sub = cls[sel]
        sub[a > 0.5] = gclass
        cls[sel] = sub


def frieze(ctx, sel, u, v, period, base_hex, tri=LAPIS, line=GOLD, lwv=0.12, down=False, fill=None):
    """Lapis and gold triangle frieze on texels `sel`: u runs along the band (studs or any
    unit matching `period`), v = 0..1 across it. Gold lines lwv thick (in v units) above and
    below, triangles pointing up (down=True: hanging from the top line). fill: band ground."""
    vv = (1.0 - v) if down else v
    inb = Q.smooth(-0.015, 0.015, v) * (1 - Q.smooth(0.985, 1.015, v))
    if fill:
        repaint(ctx, sel, inb[sel], fill, base_hex, 2)
    a_tri = Q.tri_band(u + period / 2.0, vv, period, aa=0.1) * inb
    repaint(ctx, sel, a_tri[sel], tri, base_hex, 0)
    lo = Q.smooth(-lwv - 0.015, -lwv + 0.015, v) * (1 - Q.smooth(-0.015, 0.015, v))
    hi = Q.smooth(0.985, 1.015, v) * (1 - Q.smooth(1 + lwv - 0.015, 1 + lwv + 0.015, v))
    repaint(ctx, sel, (lo + hi)[sel], line, base_hex, 2)


def box_u(ctx):
    """Along-the-face coordinate on the side faces of an axis-aligned box: x on the
    front/back faces, y on the side faces."""
    P, FN = ctx["P"], ctx["FN"]
    return np.where(np.abs(FN[:, 1]) >= np.abs(FN[:, 0]), P[:, 0], P[:, 1])


def sd_poly_seg(px, py, pts, w):
    """Distance (minus w) from points to a polyline."""
    d = np.full(px.shape, 1e9)
    for (ax, ay), (bx, by) in zip(pts[:-1], pts[1:]):
        d = np.minimum(d, Q._sd_seg(px, py, ax, ay, bx, by, w))
    return d

# ----------------------------------------------------------------- papyrus column


def column(A, H):
    """Floor pivot, design coords: base on z = 0, axis on x = y = 0."""
    sh = H - 12.0
    plinth = sand_part(A, seed=1)
    A.cbox(plinth, (-1.05, -1.05, 0.0), (1.05, 1.05, 0.9), c=0.07, skip=("bottom",))
    step = gold_part(A, seed=2)
    A.lathe(step, [(0.88, 0.88), (0.95, 0.95), (0.95, 1.08), (0.85, 1.2)], n=16, cap_bottom=False, cap_top=True)
    zs1 = 8.85 + sh
    shaft = sand_part(A, uv="prim", seed=3, smooth_angle=60.0, pits=0.08, blot=0.1)
    A.lathe(shaft, [(0.8, 1.18), (0.81, 2.6), (0.785, 1.18 + (zs1 - 1.18) * 0.62), (0.72, zs1 + 0.02)], n=16,
            cap_bottom=False, cap_top=False)
    g1 = gold_part(A, seed=4)
    A.lathe(g1, [(0.7, zs1 - 0.02), (0.78, zs1 + 0.03), (0.78, zs1 + 0.19), (0.72, zs1 + 0.23)], n=16,
            cap_bottom=False, cap_top=False)
    lb = lapis_part(A, seed=5)
    A.lathe(lb, [(0.72, zs1 + 0.22), (0.755, zs1 + 0.26), (0.755, zs1 + 0.49), (0.72, zs1 + 0.53)], n=16,
            cap_bottom=False, cap_top=False)
    g2 = gold_part(A, seed=6)
    A.lathe(g2, [(0.72, zs1 + 0.52), (0.78, zs1 + 0.56), (0.78, zs1 + 0.7), (0.69, zs1 + 0.75)], n=16,
            cap_bottom=False, cap_top=False)
    # the capital flares well past the plinth (the concept's open papyrus head), a thin abacus on it
    zc0, capH = zs1 + 0.72, 2.12
    cap = sand_part(A, uv="prim", seed=7, smooth_angle=50.0, edge_light=0.35)
    prof = [(0.68, zc0), (0.76, zc0 + 0.3), (0.92, zc0 + 0.8), (1.08, zc0 + 1.3), (1.18, zc0 + 1.72),
            (1.16, zc0 + 1.95), (0.92, zc0 + capH)]
    fs = A.lathe(cap, prof, n=24, phase=0.0, cap_bottom=False, cap_top=False)
    # scalloped rim: 8 petal lobes, one facing the front (+Y), growing toward the top
    for v in verts_of(fs):
        t = (v.co.z - zc0) / capH
        if t <= 0.05 or t > 0.97:
            continue
        a = math.atan2(v.co.y, v.co.x)
        k = 1 + 0.075 * min(1.0, t * 1.6) * math.cos(8 * a)
        v.co.x *= k
        v.co.y *= k
    abacus = sand_part(A, seed=8)
    A.cbox(abacus, (-0.95, -0.95, zc0 + capH - 0.02), (0.95, 0.95, H), c=0.05)

    def paint_fn(asset, ctx):
        P, FN, pid = ctx["P"], ctx["FN"], ctx["pid"]
        # plinth: lapis triangle frieze between two gold lines on all four sides
        mp = pid == plinth["id"]
        frieze(ctx, mp & (np.abs(FN[:, 2]) < 0.4), box_u(ctx), (P[:, 2] - 0.24) / 0.44, 0.4, SAND, lwv=0.1)
        # shaft: a band of triangles at the foot (pointing up) and under the neck (hanging)
        ms = pid == shaft["id"]
        ang = np.arctan2(P[:, 1], P[:, 0])
        u = (ang - math.pi / 2) * 0.8
        per = 2 * math.pi * 0.8 / 12
        frieze(ctx, ms, u, (P[:, 2] - 1.36) / 0.42, per, SAND, lwv=0.12)
        frieze(ctx, ms, u, (P[:, 2] - (zs1 - 0.56)) / 0.42, per, SAND, lwv=0.12, down=True)
        # gold-inlaid papyrus: a stem and a fan of leaves under the top frieze, four times round
        # the shaft (front first), as on the concept's column
        z_lo, zf = zs1 - 2.75, zs1 - 1.42
        sel = ms & (P[:, 2] > z_lo - 0.1) & (P[:, 2] < zf + 0.75)
        if sel.any():
            th = ang[sel]
            z = P[sel, 2]
            carve = np.zeros(len(z))
            for tc in (math.pi / 2, 0.0, math.pi, -math.pi / 2):
                du = (np.mod(th - tc + math.pi, 2 * math.pi) - math.pi) * 0.8
                stem = Q._cov(np.maximum(np.abs(du) - 0.05, np.maximum(z_lo - z, z - zf)), 0.012)
                fan = 0.0
                for ph, L in ((-62, 0.5), (-37, 0.6), (-13, 0.66), (13, 0.66), (37, 0.6), (62, 0.5)):
                    pr = math.radians(ph)
                    al = du * math.sin(pr) + (z - zf) * math.cos(pr)
                    pe = du * math.cos(pr) - (z - zf) * math.sin(pr)
                    s = np.clip((al - 0.04) / (L - 0.04), 0, 1)
                    w = 0.095 * np.sin(math.pi * s) ** 0.7
                    fan = np.maximum(fan, Q._cov(np.maximum(np.abs(pe) - w, np.maximum(0.04 - al, al - L)), 0.012))
                for ph in (-38, 38):                        # sheath leaves at the stem foot
                    pr = math.radians(ph)
                    al = du * math.sin(pr) + (z - z_lo) * math.cos(pr)
                    pe = du * math.cos(pr) - (z - z_lo) * math.sin(pr)
                    s = np.clip(al / 0.34, 0, 1)
                    w = 0.06 * np.sin(math.pi * s) ** 0.7
                    fan = np.maximum(fan, Q._cov(np.maximum(np.abs(pe) - w, np.maximum(-al, al - 0.34)), 0.012))
                carve = np.maximum(carve, np.maximum(stem, fan))
            idx = np.nonzero(sel)[0]
            full = np.zeros(len(P))
            full[idx] = carve
            repaint(ctx, sel, full[sel] * 0.92, "#D19A2A", SAND, 2)
        # capital: lapis petals outlined in gold, small gold petals between, gold foot and lip
        mc = pid == cap["id"]
        if mc.any():
            t = (P[:, 2] - zc0) / capH
            a = np.mod((ang - math.pi / 2) / (math.pi / 4) + 0.5, 1.0) - 0.5
            w = 0.34 * np.clip(1 - t, 0, 1) ** 0.65
            inr = (t > 0.07) & (t < 0.97)
            leaf = Q.smooth(-0.025, 0.0, w - np.abs(a)) * inr
            repaint(ctx, mc, np.ones(int(mc.sum())), GOLD, SAND, 2)       # a gold head ...
            repaint(ctx, mc, leaf[mc], LAPIS, SAND, 0)                     # ... with broad lapis petals
            mid = (1 - Q.smooth(0.012, 0.03, np.abs(a))) * leaf * (t < 0.8)
            repaint(ctx, mc, mid[mc] * 0.8, "#8C6214", SAND)                # a dark gold midrib
        # abacus: a gold line round its foot
        ma = (pid == abacus["id"]) & (np.abs(FN[:, 2]) < 0.4)
        zl = zc0 + capH
        k = Q.smooth(zl + 0.04, zl + 0.06, P[:, 2]) * (1 - Q.smooth(zl + 0.13, zl + 0.15, P[:, 2]))
        repaint(ctx, ma, k[ma], GOLD, SAND, 2)
    A.extra["paint_fn"] = paint_fn
    return A


def build_Column_Papyrus():
    return column(asset_for("Column_Papyrus"), 12.0)


def build_Column_Papyrus_Short():
    return column(asset_for("Column_Papyrus_Short"), 8.0)

# ----------------------------------------------------------------- brass lantern (hexagonal)


def hex_lantern(A, cx, cy, zb, s=1.0, seed=0, w=1.0):
    """Hexagonal brass lantern standing on zb (top of its drop finial's base), a flat pane
    toward the front (+Y). Height from the drop tip (zb - 0.42 s) to the knob top
    (zb + 2.08 s); w widens it (radial sizes x w). Returns (glass centre, knob top z)."""
    q = s * w                                  # radial unit
    R = 0.44 * q
    z0 = zb + 0.26 * s
    z1 = z0 + 0.92 * s
    drop = gold_part(A, seed=1 + seed)
    A.lathe(drop, [(0.0, zb - 0.42 * s), (0.07 * q, zb - 0.38 * s), (0.11 * q, zb - 0.28 * s),
                   (0.055 * q, zb - 0.19 * s), (0.14 * q, zb - 0.08 * s), (0.25 * q, zb + 0.01)],
            n=8, center=(cx, cy), cap_top=False)
    base = brass_part(A, seed=2 + seed)
    A.lathe(base, [(0.22 * q, zb), (0.47 * q, zb + 0.07 * s), (0.54 * q, zb + 0.11 * s), (0.54 * q, zb + 0.21 * s),
                   (0.47 * q, z0)], n=6, phase=0.0, center=(cx, cy), cap_bottom=False, cap_top=True)
    band = lapis_part(A, seed=8 + seed)        # a crisp lapis ring, geometry (a painted band smeared)
    A.lathe(band, [(0.535 * q, zb + 0.12 * s), (0.565 * q, zb + 0.13 * s), (0.565 * q, zb + 0.19 * s),
                   (0.535 * q, zb + 0.2 * s)], n=6, phase=0.0, center=(cx, cy), cap_bottom=False, cap_top=False)
    glass = A.part("glass", uv="prim", pattern="glass", glow_center=(cx, cy, (z0 + z1) / 2), glow_r=0.5 * q,
                   edge_light=0.0, top_light=0.0, height_grad=False, ao_floor=1.0, jitter=0.0)
    A.lathe(glass, [(R, z0), (R, z1)], n=6, phase=0.0, center=(cx, cy), cap_bottom=False, cap_top=False)
    post = brass_part(A, seed=3 + seed, streak=0.0)
    for k in range(6):
        a = 2 * math.pi * k / 6
        A.lathe(post, [(0.05 * q, z0 - 0.01), (0.05 * q, z1 + 0.01)], n=4, phase=a + math.pi / 4,
                center=(cx + R * math.cos(a), cy + R * math.sin(a)), cap_bottom=False, cap_top=False)
    # a mid rail round the panes: each pane reads as two lights, the lantern as made, not a lamp shade
    rail = brass_part(A, seed=4 + seed, streak=0.0)
    zr = z0 + 0.62 * (z1 - z0)
    A.lathe(rail, [(R + 0.005, zr - 0.025 * s), (R + 0.03 * q, zr), (R + 0.005, zr + 0.025 * s)], n=6, phase=0.0,
            center=(cx, cy), cap_bottom=False, cap_top=False)
    cor = gold_part(A, seed=5 + seed)
    A.lathe(cor, [(0.46 * q, z1), (0.56 * q, z1 + 0.05 * s), (0.56 * q, z1 + 0.15 * s), (0.5 * q, z1 + 0.18 * s)],
            n=6, phase=0.0, center=(cx, cy), cap_bottom=True, cap_top=False)
    roof = brass_part(A, seed=6 + seed)
    A.lathe(roof, [(0.5 * q, z1 + 0.17 * s), (0.48 * q, z1 + 0.3 * s), (0.38 * q, z1 + 0.47 * s),
                   (0.23 * q, z1 + 0.6 * s), (0.11 * q, z1 + 0.68 * s)], n=6, phase=0.0, center=(cx, cy),
            cap_bottom=False, cap_top=False)
    knob = gold_part(A, seed=7 + seed)
    A.lathe(knob, [(0.11 * q, z1 + 0.66 * s), (0.15 * q, z1 + 0.72 * s), (0.11 * q, z1 + 0.8 * s),
                   (0.05 * q, z1 + 0.86 * s), (0.0, z1 + 0.9 * s)], n=8, center=(cx, cy), cap_bottom=False)
    return Vector((cx, cy, (z0 + z1) / 2)), z1 + 0.9 * s


LANTERN_H = 0.26 + 0.92 + 0.9           # zb -> knob top, in units of s

# ----------------------------------------------------------------- wall lantern


def build_WallLantern_Brass():
    A = asset_for("WallLantern_Brass")
    # one swan-neck arm rising from the plate, over the lantern, ending in a small scroll; the
    # lantern hangs from it by a gold ring (the concept's wall lantern)
    s, w, cy = 0.9, 1.3, 0.85
    hoop_r, wire = 0.12, 0.03
    arm_r, arm_top = 0.048, 2.85
    hc = arm_top - (hoop_r - wire - arm_r)               # the arm rests inside the ring's top
    knob_top = hc - hoop_r - wire + 0.02
    zb = knob_top - LANTERN_H * s
    glass_c, _ = hex_lantern(A, 0.0, cy, zb, s=s, w=w)
    plate = brass_part(A, uv="planar", seed=8, streak=0.0)
    poly = [(-0.22, 1.72), (0.0, 1.5), (0.22, 1.72), (0.22, 2.72), (0.0, 2.98), (-0.22, 2.72)]
    A.prism(plate, [(x, 0.0, z) for x, z in poly], (0, 0.1, 0), c=0.025, skip_back=True)
    arm = brass_part(A, seed=9, streak=0.3)
    pts = [(0, 0.05, 2.12), (0, 0.18, 2.28), (0, 0.3, 2.53), (0, 0.45, 2.74), (0, 0.62, arm_top - 0.01),
           (0, cy - 0.1, arm_top + 0.005), (0, cy, arm_top), (0, cy + 0.13, arm_top - 0.03), (0, cy + 0.24, 2.74),
           (0, cy + 0.27, 2.63), (0, cy + 0.2, 2.56), (0, cy + 0.12, 2.6)]
    A.sweep(arm, pts, arm_r, n=6, cap0=False, cap1=True)
    hoop = gold_part(A, seed=10)
    loop_tube(A, hoop, [(hoop_r * math.cos(a), cy, hc + hoop_r * math.sin(a))
                        for a in (2 * math.pi * k / 8 for k in range(8))], (0, 1, 0), wire, n=4)
    for z in (1.75, 2.76):
        A.stamp("bolt", (0, 0.1, z), (0, 1, 0), (0, 0, 1), 0.06, pids={plate["id"]}, depth=0.04,
                color="#FFE08A", rim="#6E4714", gclass=2)
    A.extra["light_point"] = tuple(glass_c)
    return A

# ----------------------------------------------------------------- hanging lantern


def build_HangingLantern_Brass():
    A = asset_for("HangingLantern_Brass")
    s = 1.0
    rose = gold_part(A, seed=1)
    A.lathe(rose, [(0.1, -0.26), (0.22, -0.18), (0.34, -0.07), (0.34, 0.0)], n=8, cap_bottom=True, cap_top=False)
    Lk, Wk, r = 0.42, 0.24, 0.042
    pitch = Lk - 4 * r + 0.008
    zc = -0.18 - Lk / 2 + r
    last_c, last_odd = zc, False
    for i in range(4):
        link = brass_part(A, seed=20 + i, streak=0.0, edge_light=0.85, ao_floor=0.6)
        cl = stadium(Lk - 2 * r, Wk - 2 * r)
        if i % 2 == 0:
            pts, pn = [(a, 0.0, zc + z) for a, z in cl], (0, 1, 0)
        else:
            pts, pn = [(0.0, a, zc + z) for a, z in cl], (1, 0, 0)
        loop_tube(A, link, pts, pn, r, n=4)
        last_c, last_odd = zc, i % 2 == 1
        zc -= pitch
    hr, hw_r = 0.13, 0.035
    bottom_wire = last_c - (Lk / 2 - r)
    hc = bottom_wire + r + hw_r + 0.004 - hr
    hoop = gold_part(A, seed=30)
    if last_odd:
        hp, hn = [(hr * math.cos(a), 0.0, hc + hr * math.sin(a)) for a in (2 * math.pi * k / 8 for k in range(8))], (0, 1, 0)
    else:
        hp, hn = [(0.0, hr * math.cos(a), hc + hr * math.sin(a)) for a in (2 * math.pi * k / 8 for k in range(8))], (1, 0, 0)
    loop_tube(A, hoop, hp, hn, hw_r, n=4)
    knob_top = hc - hr + 0.02
    zb = knob_top - LANTERN_H * s
    glass_c, _ = hex_lantern(A, 0.0, 0.0, zb, s=s, seed=5, w=1.25)
    A.extra["light_point"] = tuple(glass_c)
    return A

# ----------------------------------------------------------------- banner


def build_Banner_SunDisk():
    A = asset_for("Banner_SunDisk")
    W, ztop, zside, ztip = 1.3, 6.55, 1.62, 0.8
    NC, NR = 8, 10

    def zbot(x):
        return ztip + (zside - ztip) * abs(x) / W

    def yf(x, z):
        f = 1 - (z - ztip) / (ztop - ztip)
        return 0.3 + 0.12 * math.sin(2 * math.pi * (x + 0.15) / 1.3) * (0.3 + 0.7 * f) + 0.05 * f

    th = 0.05
    cloth = A.part("lapiscloth", uv="prim", pattern="cloth", edge_light=0.3, top_light=0.12, jitter=0.0,
                   ao_floor=0.6, seed=1, weave=0.0)
    bm = A.bm
    F, B = [], []
    for i in range(NC + 1):
        x = -W + 2 * W * i / NC
        cf, cb = [], []
        for j in range(NR + 1):
            z = ztop + (zbot(x) - ztop) * j / NR
            y = yf(x, z)
            cf.append(bm.verts.new((x, y, z)))
            cb.append(bm.verts.new((x, y - th, z)))
        F.append(cf)
        B.append(cb)
    for i in range(NC):
        for j in range(NR):
            q = [F[i][j], F[i + 1][j], F[i + 1][j + 1], F[i][j + 1]]
            gam._face(bm, q, (0, 1, 0), [(v.co.x, v.co.z) for v in q])
            q = [B[i][j], B[i][j + 1], B[i + 1][j + 1], B[i + 1][j]]
            gam._face(bm, q, (0, -1, 0), [(-v.co.x + 4.0, v.co.z) for v in q])
    for i in (0, NC):
        for j in range(NR):
            q = [F[i][j], F[i][j + 1], B[i][j + 1], B[i][j]]
            gam._face(bm, q, (1 if i else -1, 0, 0),
                      [(9.0 + (i > 0) * 0.5 + (v in (B[i][j], B[i][j + 1])) * th, v.co.z) for v in q])
    for i in range(NC):
        q = [F[i][NR], F[i + 1][NR], B[i + 1][NR], B[i][NR]]
        gam._face(bm, q, ("from", (0, 0.27, 2.2)),
                  [(10.5 + v.co.x * 1.2, (v in (B[i][NR], B[i + 1][NR])) * th) for v in q])
    A.claim(cloth)
    # fringe: gold and lapis teeth hanging from the V edge, alternating, 5 a side
    K = 5
    for sx in (-1, 1):
        for j in range(K):
            xa, xb = sx * W * j / K, sx * W * (j + 1) / K
            xm = (xa + xb) / 2
            key = "gold" if j % 2 == 0 else "lapis"
            tp = (gold_part if key == "gold" else lapis_part)(A, uv="planar", streak=0.0, edge_light=0.5,
                                                              seed=40 + j + (sx > 0) * 10)
            pa = (xa, zbot(xa))
            pb = (xb, zbot(xb))
            pm = (xm, zbot(xm) - 0.3)
            fr = [bm.verts.new((x, yf(x, max(z, ztip)) + 0.008, z)) for x, z in (pa, pb, pm)]
            bk = [bm.verts.new((x, yf(x, max(z, ztip)) - th - 0.008, z)) for x, z in (pa, pb, pm)]
            cen = Vector(((xa + xb + xm) / 3, 0.28, (pa[1] + pb[1] + pm[1]) / 3))
            gam._face(bm, fr, (0, 1, 0))
            gam._face(bm, bk, (0, -1, 0))
            for a_, b_ in ((0, 2), (2, 1)):
                gam._face(bm, [fr[a_], fr[b_], bk[b_], bk[a_]], ("from", cen))
            A.claim(tp)
    sleeve = A.part("lapiscloth", uv="prim", pattern="cloth", edge_light=0.4, top_light=0.2, jitter=0.0, seed=2,
                    fold_light=0.0, fold_dark=0.0)
    A.lathe(sleeve, [(0.17, -1.32), (0.17, 1.32)], n=10, matrix=T((0, 0.3, 6.6)) @ Z2X)
    rod = gold_part(A, seed=5)
    A.lathe(rod, [(0.12, -1.48), (0.12, 1.48)], n=8, cap_bottom=False, cap_top=False, matrix=T((0, 0.3, 6.6)) @ Z2X)
    for sx in (-1, 1):
        band = lapis_part(A, seed=6)
        A.lathe(band, [(0.145, -0.06), (0.145, 0.06)], n=8, matrix=T((sx * 1.4, 0.3, 6.6)) @ Z2X)
        fin = gold_part(A, seed=7)
        A.lathe(fin, [(0.14, 0.0), (0.175, 0.05), (0.1, 0.13), (0.2, 0.23), (0.125, 0.37), (0.0, 0.58)],
                n=8, cap_bottom=False, matrix=T((sx * 1.48, 0.3, 6.6)) @ Ry(90 * sx))
        hook = gold_part(A, uv="planar", seed=8, streak=0.0)
        x0, x1 = sorted((sx * 1.3, sx * 1.36))
        A.cbox(hook, (x0, 0.0, 6.43), (x1, 0.42, 6.51), c=0.015, skip=("front", "back"))
        A.cbox(hook, (x0, 0.42, 6.43), (x1, 0.48, 6.72), c=0.015)
    tass = gold_part(A, seed=9, streak=0.0)
    ty = yf(0.0, ztip) - th / 2
    A.lathe(tass, [(0.0, 0.08), (0.12, 0.12), (0.1, 0.3), (0.05, 0.38), (0.08, 0.46), (0.045, 0.62),
                   (0.03, ztip + 0.02)], n=8, center=(0.0, ty))
    A.stamp("sunwing", (0.0, 0.33, 4.35), (0, 1, 0), (0, 0, 1), 1.5, pids={cloth["id"]}, depth=0.32, gclass=2)

    def paint_fn(asset, ctx):
        P, FN, pid = ctx["P"], ctx["FN"], ctx["pid"]
        m = (pid == cloth["id"]) & (FN[:, 1] > 0.3)
        x, z = np.abs(P[:, 0]), P[:, 2]
        d_side = W - x
        nx, nz = -(zside - ztip), W
        ln = math.hypot(nx, nz)
        d_v = (x * nx + (z - ztip) * nz) / ln
        d_top = 6.42 - z
        d = np.minimum(np.minimum(d_side, d_v), d_top)
        band = Q.smooth(0.08, 0.1, d) * (1 - Q.smooth(0.22, 0.24, d))
        thin = Q.smooth(0.3, 0.315, d) * (1 - Q.smooth(0.34, 0.355, d))
        repaint(ctx, m, np.clip(band + thin, 0, 1)[m], GOLD, CLOTH, 2)
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- clay jars


JAR_GOLD, JAR_LAPIS = "#C4922A", "#1A6B69"     # the band on clay: an ochre gold, not lemon


def jar(A, prof, style, n=18, seed=0):
    body = A.part(style, uv="prim", pattern="clay", edge_light=0.35, top_light=0.25, jitter=0.0, ao_floor=0.5,
                  seed=seed, smooth_angle=75.0)
    A.lathe(body, prof, n=n, phase=0.0, cap_bottom=False, cap_top=True)
    return body


def jar_paint(body, base_hex, bands, lines, mouth):
    """bands: (z0, z1, n_triangles) gold band with lapis triangles and dark edge lines;
    lines: (z0, z1, hex) plain painted rings; mouth: (r_in, z_floor) the dark inside."""
    def paint_fn(asset, ctx):
        P, pid = ctx["P"], ctx["pid"]
        m = pid == body["id"]
        ang = np.arctan2(P[:, 1], P[:, 0])
        z = P[:, 2]
        for z0, z1, ntri in bands:
            v = (z - z0) / (z1 - z0)
            frieze(ctx, m, (ang - math.pi / 2) / (2 * math.pi) * ntri, v, 1.0, base_hex, tri=JAR_LAPIS, line=LINE,
                   lwv=0.09, fill=JAR_GOLD)
        for z0, z1, hexc in lines:
            k = Q.smooth(z0 - 0.008, z0 + 0.008, z) * (1 - Q.smooth(z1 - 0.008, z1 + 0.008, z))
            repaint(ctx, m, k[m], hexc, base_hex, 0 if hexc == LAPIS else 2)
        r_in, z_fl = mouth
        rr = np.hypot(P[:, 0], P[:, 1])
        inside = (rr < r_in + 0.012) & (z > z_fl - 0.01) & m
        dep = np.clip((z - z_fl) / 0.25, 0, 1)
        repaint(ctx, inside, (0.85 - 0.45 * dep[inside]), "#4A2410", base_hex)
    return paint_fn


def build_Jar_Clay_A():
    A = asset_for("Jar_Clay_A")
    prof = [(0.3, 0.0), (0.4, 0.05), (0.5, 0.22), (0.57, 0.52), (0.58, 0.82), (0.53, 1.1), (0.4, 1.34),
            (0.27, 1.48), (0.23, 1.62), (0.27, 1.74), (0.32, 1.8), (0.3, 1.87), (0.22, 1.87), (0.19, 1.62)]
    body = jar(A, prof, "clay", seed=1)
    for sx in (-1, 1):
        h = A.part("clay", uv="prim", pattern="clay", edge_light=0.45, top_light=0.3, jitter=0.0, ao_floor=0.5,
                   seed=2, smooth_angle=80.0)
        pts = [(sx * 0.19, 0, 1.62), (sx * 0.34, 0, 1.7), (sx * 0.47, 0, 1.68), (sx * 0.56, 0, 1.58),
               (sx * 0.6, 0, 1.45), (sx * 0.59, 0, 1.32), (sx * 0.54, 0, 1.2), (sx * 0.47, 0, 1.12)]
        A.sweep(h, pts, 0.072, n=8, cap0=False, cap1=False)
    A.extra["paint_fn"] = jar_paint(body, "#C8693A", [(0.98, 1.26, 10)], [(0.38, 0.44, JAR_LAPIS)], (0.22, 1.62))
    return A


def build_Jar_Clay_B():
    A = asset_for("Jar_Clay_B")
    prof = [(0.27, 0.0), (0.37, 0.05), (0.46, 0.28), (0.5, 0.58), (0.47, 0.92), (0.37, 1.18), (0.27, 1.3),
            (0.26, 1.38), (0.3, 1.44), (0.28, 1.5), (0.2, 1.5), (0.18, 1.3)]
    body = jar(A, prof, "clay", seed=3)
    A.extra["paint_fn"] = jar_paint(body, "#C8693A", [(0.8, 1.06, 9)], [(0.28, 0.33, GOLD)], (0.2, 1.3))
    return A


def build_Jar_Clay_C():
    A = asset_for("Jar_Clay_C")
    prof = [(r * 1.06, z * 1.25) for r, z in
            [(0.3, 0.0), (0.42, 0.05), (0.53, 0.22), (0.57, 0.42), (0.52, 0.64), (0.38, 0.8), (0.3, 0.84),
             (0.31, 0.9), (0.29, 0.95), (0.22, 0.95), (0.2, 0.8)]]
    body = jar(A, prof, "clayochre", seed=5)
    A.extra["paint_fn"] = jar_paint(body, "#D88E4A", [(0.375, 0.7, 9)], [(0.875, 0.93, JAR_LAPIS)],
                                    (0.233, 1.0))
    return A

# ----------------------------------------------------------------- cat statue


def build_CatStatue():
    A = asset_for("CatStatue")
    plinth = sand_part(A, seed=1)
    A.cbox(plinth, (-0.75, -0.65, 0.0), (0.75, 0.65, 0.45), c=0.05, skip=("bottom",))
    stone = dict(pattern="sandstone", edge_light=0.4, top_light=0.3, jitter=0.0, ao_floor=0.5, blot=0.12)
    # a seated cat built as a cat, not a cone: a slim upright torso, a chest pushed forward,
    # two straight front legs standing in front of it, round haunches both sides, a neck
    # narrower than the chest, a round head with a small muzzle and tall ears
    body = A.part("sandstone", uv="prim", seed=2, smooth_angle=70.0, **stone)
    fs = A.lathe(body, [(0.36, 0.42), (0.4, 0.6), (0.38, 0.9), (0.33, 1.2), (0.27, 1.5), (0.21, 1.78),
                        (0.17, 1.98), (0.0, 2.06)], n=12, cap_bottom=False)
    for v in verts_of(fs):
        t = min(1.0, max(0.0, (v.co.z - 0.42) / 1.6))
        v.co.x *= 0.85
        v.co.y = v.co.y * (1.0 + 0.12 * (v.co.y > 0)) - 0.2 + 0.22 * t
    chest = A.part("sandstone", uv="prim", seed=11, smooth_angle=75.0, **stone)
    A.lathe(chest, sphere_prof(0.3, 5), n=10, matrix=T((0.0, 0.1, 1.32)) @ Dg(0.88, 0.8, 1.35))
    for sx in (-1, 1):
        hp = A.part("sandstone", uv="prim", seed=3, smooth_angle=75.0, **stone)
        A.lathe(hp, sphere_prof(0.34, 5), n=8, matrix=T((sx * 0.27, -0.14, 0.76)) @ Dg(0.75, 1.15, 1.0))
        leg = A.part("sandstone", uv="prim", seed=4, smooth_angle=75.0, **stone)
        A.tube(leg, [(sx * 0.125, 0.3, 1.28), (sx * 0.13, 0.36, 0.9), (sx * 0.135, 0.4, 0.5)], [0.12, 0.115, 0.11],
               n=8)
        paw = A.part("sandstone", uv="prim", seed=5, smooth_angle=75.0, **stone)
        A.lathe(paw, [(0.135, 0.0), (0.13, 0.06), (0.08, 0.13), (0.0, 0.15)], n=8, cap_bottom=False,
                matrix=T((sx * 0.135, 0.45, 0.44)) @ Dg(1.0, 1.3, 1.0))
        ear = A.part("sandstone", uv="prim", seed=6, smooth_angle=0.0, **dict(stone, edge_light=0.35))
        A.lathe(ear, [(0.15, 0.0), (0.0, 0.44)], n=4, phase=math.pi / 4, cap_bottom=False,
                matrix=T((sx * 0.17, 0.12, 2.45)) @ Ry(14 * sx) @ Dg(1.0, 0.55, 1.0))
    head = A.part("sandstone", uv="prim", seed=7, smooth_angle=75.0, **stone)
    A.lathe(head, sphere_prof(0.33, 6), n=14, matrix=T((0.0, 0.14, 2.32)) @ Dg(1.0, 0.92, 0.88))
    muz = A.part("sandstone", uv="prim", seed=8, smooth_angle=80.0, **stone)
    A.lathe(muz, sphere_prof(0.12, 4), n=8, matrix=T((0.0, 0.37, 2.22)) @ Dg(1.25, 0.6, 0.75))
    tail = A.part("sandstone", uv="prim", seed=9, smooth_angle=75.0, **stone)
    A.tube(tail, [(0.22, -0.5, 0.52), (0.46, -0.3, 0.5), (0.52, 0.04, 0.5), (0.44, 0.36, 0.5), (0.27, 0.56, 0.51)],
           [0.085, 0.08, 0.075, 0.07, 0.065], n=6, tip=0.04)
    collar = gold_part(A, seed=10)
    fs = A.ring(collar, (0.0, 0.0, 0.0), 0.225, 0.075, n_major=12, n_minor=5)
    bmesh.ops.transform(A.bm, matrix=T((0.0, 0.0, 1.86)) @ Rx(-12) @ Dg(0.9, 1.12, 1.0), verts=verts_of(fs))
    gem = A.part("gem", uv="prim", pattern="metal", edge_light=0.8, top_light=0.4, jitter=0.0, ao_floor=0.7,
                 height_grad=False)
    gy = 0.225 * 1.12 + 0.075 + 0.02
    A.lathe(gem, [(0.0, -0.1), (0.09, 0.0), (0.0, 0.1)], n=4, phase=0.0,
            matrix=T((0.0, gy, 1.8)) @ Dg(1.0, 0.55, 1.0) @ Z2Y)
    A.stamp("glint", (-0.03, gy + 0.05, 1.83), (0, 1, 0), (0, 0, 1), 0.05, pids={gem["id"]}, depth=0.1, facing=0.2)
    A.stamp("catface", (0.0, 0.46, 2.32), (0, 1, 0), (0, 0, 1), 0.3, pids={head["id"], muz["id"]}, depth=0.3,
            facing=0.45)

    def paint_fn(asset, ctx):
        P, FN, pid = ctx["P"], ctx["FN"], ctx["pid"]
        mp = (pid == plinth["id"]) & (np.abs(FN[:, 2]) < 0.4)
        frieze(ctx, mp, box_u(ctx), (P[:, 2] - 0.12) / 0.22, 0.3, SAND, lwv=0.14)
        # inner ears: a warmer, darker sandstone on the front face of each ear
        eid = [p["id"] for p in asset.parts if p["style"] == "sandstone" and p.get("seed") == 6]
        me = np.isin(pid, eid) & (FN[:, 1] > 0.3)
        k = np.ones(len(P))
        repaint(ctx, me, (k * 0.65)[me], "#A2643A", SAND)
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- scarab relief


def build_ScarabRelief():
    A = asset_for("ScarabRelief")
    c = 0.88
    octo = [(-1.5 + c, 0.0), (1.5 - c, 0.0), (1.5, c), (1.5, 3.0 - c), (1.5 - c, 3.0), (-1.5 + c, 3.0),
            (-1.5, 3.0 - c), (-1.5, c)]
    plaque = sand_part(A, seed=1)
    A.prism(plaque, [(x, 0.0, z) for x, z in octo], (0, 0.32, 0), c=0.07, skip_back=True)
    front = max((f for f in A.faces_of([plaque["id"]]) if f.normal.y > 0.99), key=lambda f: f.calc_area())
    bmesh.ops.inset_region(A.bm, faces=[front], thickness=0.24, depth=-0.08, use_even_offset=True)
    A.claim(plaque, [f for f in A.bm.faces if f[A.L_pid] == 0])     # the recess walls, if inset left them blank
    field = sand_part(A, seed=2, blot=0.15)
    A.claim(field, [front])
    yF = 0.32 - 0.08                                      # the recessed field's face
    gz = -0.12                                            # the scarab sits a little low: the wings' room

    def g(**kw):
        return gold_part(A, **kw)
    ab = g(seed=3, streak=0.25)
    A.lathe(ab, [(0.42, 0.0), (0.41, 0.07), (0.34, 0.16), (0.2, 0.23), (0.0, 0.26)], n=12,
            matrix=T((0, yF - 0.01, 1.25 + gz)) @ Dg(0.82, 1.0, 1.12) @ Z2Y, cap_bottom=False)
    tx = g(seed=4, streak=0.25)
    A.lathe(tx, [(0.3, 0.0), (0.29, 0.06), (0.22, 0.14), (0.1, 0.19), (0.0, 0.2)], n=10,
            matrix=T((0, yF - 0.01, 1.86 + gz)) @ Dg(1.0, 1.0, 0.62) @ Z2Y, cap_bottom=False)
    hd = g(seed=5, streak=0.25)
    A.lathe(hd, [(0.15, 0.0), (0.14, 0.05), (0.08, 0.1), (0.0, 0.12)], n=8,
            matrix=T((0, yF - 0.01, 2.13 + gz)) @ Dg(1.15, 1.0, 0.8) @ Z2Y, cap_bottom=False)
    # broad wings spread level across the plaque (the concept), feather tips scalloped below
    wing_pts = [(0.2, 1.86), (0.5, 1.92), (0.85, 1.98), (1.12, 2.03), (1.22, 1.96), (1.2, 1.8), (1.12, 1.72),
                (1.14, 1.55), (1.0, 1.6), (1.01, 1.42), (0.86, 1.5), (0.86, 1.32), (0.7, 1.42), (0.69, 1.25),
                (0.54, 1.37), (0.5, 1.22), (0.38, 1.34), (0.31, 1.24), (0.2, 1.42)]
    wings = []
    for sx in (-1, 1):
        w = lapis_part(A, uv="planar", seed=6, edge_light=0.5)
        pts = [(sx * x, yF - 0.01, z + gz) for x, z in wing_pts]
        if sx < 0:
            pts = pts[::-1]
        A.prism(w, pts, (0, 0.09, 0), c=0.022, skip_back=True)
        wings.append(w)
    legs = [[(0.18, 2.0), (0.32, 2.12), (0.36, 2.28), (0.3, 2.44), (0.2, 2.5)],       # front pair, round the head
            [(0.3, 1.1), (0.5, 0.98), (0.58, 0.84)],
            [(0.24, 0.88), (0.4, 0.74), (0.44, 0.56)]]
    for sx in (-1, 1):
        for L in legs:
            lp = g(seed=7, streak=0.0, edge_light=0.6)
            A.sweep(lp, [(sx * x, yF + 0.04, z + gz) for x, z in L], 0.062, n=6, cap0=False, cap1=True)

    def paint_fn(asset, ctx):
        P, FN, pid, EFl = ctx["P"], ctx["FN"], ctx["pid"], None
        # wings: lapis feathers in rows, gold coverts along the top, gold separators and outline
        for w in wings:
            m = (pid == w["id"])
            if not m.any():
                continue
            ax = np.abs(P[:, 0])
            z = P[:, 2] - gz
            fr = m & (FN[:, 1] > 0.8)
            # feather lines radiate from the wing root (0.1, 1.55)
            ang = np.arctan2(z - 1.62, ax - 0.05)
            f = np.mod(ang / math.radians(17.0) + 0.5, 1.0)
            sep = 1 - Q.smooth(0.05, 0.12, np.minimum(f, 1 - f))
            rr = np.hypot(ax - 0.05, z - 1.62)
            row = 1 - Q.smooth(0.015, 0.035, np.abs(rr - 0.6))
            top = Q.smooth(-0.012, 0.012, z - (1.74 + 0.16 * np.clip(ax - 0.22, 0, 2)))
            a = np.clip(np.maximum.reduce([sep * (rr > 0.3), row, top]), 0, 1)
            repaint(ctx, fr, a[fr], GOLD, LAPIS, 2)
            side = m & (FN[:, 1] <= 0.8)
            repaint(ctx, side, np.full(int(side.sum()), 0.9), GOLD, LAPIS, 2)
        # scarab: the split between the wing cases, two lines on the thorax
        ab_m = pid == ab["id"]
        k = (1 - Q.smooth(0.012, 0.025, np.abs(P[:, 0]))) * (P[:, 2] < 1.62 + gz)
        repaint(ctx, ab_m, k[ab_m] * 0.8, "#7A520F", GOLD)
        tx_m = pid == tx["id"]
        k = 1 - Q.smooth(0.01, 0.022, np.abs(np.abs(P[:, 0]) - 0.13))
        repaint(ctx, tx_m, k[tx_m] * 0.7, "#7A520F", GOLD)
        # painted cracks in the stone (the concept's worn plaque)
        ms = np.isin(pid, [plaque["id"], field["id"]]) & (FN[:, 1] > 0.5)
        x, z = P[:, 0], P[:, 2]
        cr = np.full(len(P), 1e9)
        for pts in ([(-1.38, 2.25), (-1.12, 2.12), (-1.02, 1.86), (-0.86, 1.78)],
                    [(1.45, 0.95), (1.2, 0.88), (1.08, 0.62), (0.9, 0.55), (0.82, 0.32)],
                    [(-0.5, 0.06), (-0.42, 0.3), (-0.5, 0.48)]):
            cr = np.minimum(cr, sd_poly_seg(x, z, pts, 0.012))
        a = Q._cov(cr, 0.01)
        repaint(ctx, ms, a[ms] * 0.75, "#7A4A22", SAND)
        repaint(ctx, ms, (Q._cov(cr - 0.025, 0.012) - a)[ms] * 0.35, "#FBE2AA", SAND)
        mf = (pid == field["id"])
        repaint(ctx, mf, np.full(int(mf.sum()), 0.55), "#B98A4C", SAND)
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- winged sun disk


def wing_outline(x0=0.62, x1=4.0, K=7):
    """Right wing outline in (x, z), counter-clockwise seen from the front (+Y): a broad
    wing, level at the disk then sweeping up at the tip, with K scalloped flight feathers."""
    def zt(t):
        return 1.62 + 0.38 * t ** 2.2

    def zb(t):
        return 0.15 + 1.15 * t ** 1.5
    top = [(x0 + (x1 - x0) * t, zt(t)) for t in np.linspace(0, 1, 11)]
    tip = [(x1 + 0.08, (zt(1) + zb(1)) / 2 + 0.05)]
    bot = []
    for i in range(K, 0, -1):
        tb, tm = i / K, (i - 0.5) / K
        bot.append((x0 + (x1 - x0) * tb, zb(tb)))
        bot.append((x0 + (x1 - x0) * tm + 0.07, zb(tm) - 0.2))
    bot.append((x0, zb(0)))
    return top[::-1] + [], tip, bot, zt, zb


def build_WingedSunDisk():
    A = asset_for("WingedSunDisk")
    zc = 1.0
    x0, x1, K = 0.62, 4.0, 7
    top, tip, bot, zt, zb = wing_outline(x0, x1, K)
    # polygon for the right wing (x > 0): top from root to tip, the tip, bottom back to the root
    right = top[::-1] + tip + bot
    wings = []
    for sx in (-1, 1):
        w = lapis_part(A, uv="planar", seed=1 + (sx > 0), edge_light=0.55)
        pts = [(sx * x, 0.0, z) for x, z in right]
        if sx < 0:
            pts = pts[::-1]
        A.prism(w, pts, (0, 0.22, 0), c=0.035, skip_back=True)
        wings.append(w)
    disk = gold_part(A, seed=3, streak=0.4)
    A.lathe(disk, [(0.9, 0.0), (0.9, 0.14), (0.8, 0.32), (0.55, 0.44), (0.0, 0.5)], n=16,
            matrix=T((0, 0.0, zc)) @ Z2Y, cap_bottom=False)
    rim = gold_part(A, seed=4, streak=0.2)
    A.ring(rim, (0.0, 0.14, zc), 0.95, 0.075, n_major=16, n_minor=5, axis="Y")
    A.stamp("glint", (0.32, 0.5, zc + 0.3), (0, 1, 0), (0, 0, 1), 0.12, pids={disk["id"]}, depth=0.4, facing=0.2,
            alpha=0.7)

    def paint_fn(asset, ctx):
        P, FN, pid = ctx["P"], ctx["FN"], ctx["pid"]
        m = np.isin(pid, [w["id"] for w in wings])
        ax = np.abs(P[:, 0])
        t = np.clip((ax - x0) / (x1 - x0), 0, 1)
        top_, bot_ = zt(t), zb(t)
        f = (P[:, 2] - bot_) / np.maximum(top_ - bot_, 0.05)       # 0 at the bottom edge, 1 at the top
        fr = m & (FN[:, 1] > 0.8)
        # two rows: short gold coverts on top, then long flight feathers that fan outward, one per
        # scalloped tip, lapis and a lighter teal in turn, split by gold lines
        cov_ = Q.smooth(0.7, 0.72, f)
        row1 = 1 - Q.smooth(0.0, 0.035, np.abs(f - 0.71))
        q = (ax - x0) / ((x1 - x0) / K) + 0.35 * f
        s_long = np.mod(q, 1.0)
        sep_long = (1 - Q.smooth(0.04, 0.08, np.minimum(s_long, 1 - s_long))) * (f < 0.71)
        odd = (np.mod(np.floor(q), 2) == 1) & (f < 0.7)
        repaint(ctx, fr & odd, np.full(int((fr & odd).sum()), 0.85), "#2B908B", LAPIS, 0)
        # coverts: small scale marks
        s_cov = np.mod((ax - x0) / 0.3, 1.0)
        scale_ = (1 - Q.smooth(0.03, 0.1, np.minimum(s_cov, 1 - s_cov))) * cov_ * (f < 0.95)
        gold_a = np.clip(np.maximum.reduce([cov_, row1, sep_long]), 0, 1)
        repaint(ctx, fr, gold_a[fr], GOLD, LAPIS, 2)
        repaint(ctx, fr, scale_[fr] * 0.6, "#8C6214", LAPIS)
        # a darker lapis toward each feather's root: the feathers read as layered
        root = Q.smooth(0.35, 0.7, f) * (1 - cov_)
        repaint(ctx, fr, root[fr] * 0.35, "#0D4746", LAPIS, 0)
        # the rim ring a step darker than the disk, so the disk reads framed
        mr = pid == rim["id"]
        repaint(ctx, mr, np.full(int(mr.sum()), 0.6), "#B37F1A", GOLD, 2)
        side = m & (FN[:, 1] <= 0.8)                             # gold outline: sides and chamfers
        repaint(ctx, side, np.full(int(side.sum()), 0.92), GOLD, LAPIS, 2)
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- wall niche


def build_WallNiche():
    A = asset_for("WallNiche")
    # shallower than a cabinet (1.2 proud), a deeper sill to seat the cat's plinth, a raised arch
    # moulding and a lapis keystone on the front (the concept's niche)
    D, ri, zc, zs, zt = 1.2, 1.12, 2.38, 0.35, 3.75
    back = sand_part(A, style="sandshade", seed=1, blot=0.15, edge_light=0.0)
    A.cbox(back, (-ri - 0.02, 0.15, zs), (ri + 0.02, 0.16, zc + ri + 0.03),
           skip=("front", "left", "right", "top", "bottom"))
    arc = [(-ri * math.cos(math.radians(a)), zc + ri * math.sin(math.radians(a))) for a in range(10, 90, 10)]
    half = [(-1.5, zs), (-ri, zs), (-ri, zc)] + arc + [(0.0, zc + ri), (0.0, zt), (-1.5, zt)]
    frames = []
    for sx in (-1, 1):
        fr = sand_part(A, seed=2 + (sx > 0))
        pts = [(sx * x, 0.0, z) for x, z in half]
        if sx > 0:
            pts = pts[::-1]
        prism_edges(A, fr, pts, (0, D, 0), 0.05,
                    edge_ok=lambda e: not (abs(e.verts[0].co.x) < 1e-4 and abs(e.verts[1].co.x) < 1e-4))
        frames.append(fr)
    ids = {f_["id"] + 1 for f_ in frames}
    # hidden faces: the seam between the two halves, the frame's top under the cornice and its
    # foot on the sill (they would cost a fifth of the niche's texels for nothing)
    A.drop(lambda f: f[A.L_pid] in ids and (
        (abs(f.normal.x) > 0.9 and abs(f.calc_center_median().x) < 1e-3) or
        (abs(f.normal.z) > 0.9 and abs(f.calc_center_median().z - zt) < 1e-3) or
        (abs(f.normal.z) > 0.9 and abs(f.calc_center_median().z - zs) < 1e-3 and abs(f.calc_center_median().x) > ri)))
    mould = []
    for sx in (-1, 1):
        mo = sand_part(A, seed=6 + (sx > 0), edge_light=0.65)
        r0, r1 = ri + 0.04, ri + 0.22
        outer = [(-r1, zs)] + [(-r1 * math.cos(math.radians(a)), zc + r1 * math.sin(math.radians(a)))
                               for a in range(0, 91, 10)]
        inner = [(-r0 * math.cos(math.radians(a)), zc + r0 * math.sin(math.radians(a)))
                 for a in range(90, -1, -10)] + [(-r0, zs)]
        pts = [(sx * x, D, z) for x, z in outer + inner]
        if sx > 0:
            pts = pts[::-1]
        prism_edges(A, mo, pts, (0, 0.07, 0), 0.025,
                    edge_ok=lambda e: not (abs(e.verts[0].co.x) < 1e-4 and abs(e.verts[1].co.x) < 1e-4))
        mould.append(mo)
    mids = {m_["id"] + 1 for m_ in mould}
    A.drop(lambda f: f[A.L_pid] in mids and abs(f.normal.x) > 0.9 and abs(f.calc_center_median().x) < 1e-3)
    key = lapis_part(A, uv="planar", seed=9, edge_light=0.6)
    A.prism(key, [(-0.12, D + 0.06, zc + ri + 0.0), (0.12, D + 0.06, zc + ri + 0.0), (0.18, D + 0.06, zt),
                  (-0.18, D + 0.06, zt)], (0, 0.08, 0), c=0.02, skip_back=True)
    sill = sand_part(A, seed=4)
    A.cbox(sill, (-1.62, 0.0, 0.0), (1.62, D + 0.32, zs), c=0.05, skip=("front",))
    cap = sand_part(A, seed=5)
    A.cbox(cap, (-1.66, 0.0, zt), (1.66, D + 0.12, 4.0), c=0.05, skip=("front",))

    def paint_fn(asset, ctx):
        P, FN, pid = ctx["P"], ctx["FN"], ctx["pid"]
        # the inside is warm and lit: a soft glow on the back and the soffit, darker up in the arch
        mi = (pid == back["id"])
        g = np.exp(-((P[:, 0] / 1.05) ** 2 + ((P[:, 2] - 1.35) / 1.35) ** 2))
        repaint(ctx, mi, g[mi] * 0.55, "#F4C47A", SHADE, 3)
        fid = [f_["id"] for f_ in frames]
        intr = np.isin(pid, fid) & (np.abs(FN[:, 1]) < 0.3) & (np.hypot(P[:, 0], np.maximum(P[:, 2] - zc, 0)) <
                                                               ri + 0.03) & (P[:, 2] > zs)
        dep = np.clip((P[:, 1] - 0.15) / (D - 0.15), 0, 1)
        repaint(ctx, intr, (0.7 * (1 - dep) + 0.15)[intr], "#9C6634", SAND)
        mi2 = mi & (P[:, 2] > zc)                            # darker up in the arch
        repaint(ctx, mi2, np.clip((P[mi2, 2] - zc) / ri, 0, 1) * 0.45, "#7E4E26", SHADE)
        # a gold line along the middle of the raised arch moulding
        mm = np.isin(pid, [m_["id"] for m_ in mould]) & (FN[:, 1] > 0.9)
        rr = np.where(P[:, 2] > zc, np.hypot(P[:, 0], P[:, 2] - zc), np.abs(P[:, 0]))
        k = Q.smooth(ri + 0.1, ri + 0.115, rr) * (1 - Q.smooth(ri + 0.155, ri + 0.17, rr))
        repaint(ctx, mm, k[mm], GOLD, SAND, 2)
        # the keystone: gold sides round a lapis face
        mk = pid == key["id"]
        side = mk & (FN[:, 1] <= 0.9)
        repaint(ctx, side, np.full(int(side.sum()), 0.9), GOLD, LAPIS, 2)
        # the cornice front: a lapis triangle frieze; the sill front: a gold line
        mc = (pid == cap["id"]) & (FN[:, 1] > 0.9)
        frieze(ctx, mc, P[:, 0], (P[:, 2] - (zt + 0.06)) / 0.13, 0.26, SAND, lwv=0.25)
        ms = (pid == sill["id"]) & (FN[:, 1] > 0.9)
        k = Q.smooth(0.2, 0.215, P[:, 2]) * (1 - Q.smooth(0.25, 0.265, P[:, 2]))
        repaint(ctx, ms, k[ms], GOLD, SAND, 2)
    A.extra["paint_fn"] = paint_fn
    A.extra["niche_floor_design"] = (0.0, 0.85, zs)      # a 1.3-deep plinth fits from the back panel to the sill
    return A

# ----------------------------------------------------------------- sand drift


def build_SandDrift():
    A = asset_for("SandDrift")
    X, Y0, Y1, H = 1.3, -0.55, 0.55, 0.55
    nx, ny = 11, 6
    bm = A.bm

    def h(x, y):
        sx = x / X
        fx = max(0.0, 1 - sx * sx) ** 0.9 * (1 + 0.16 * math.sin(3.1 * x + 0.6))
        ty = (y - Y0) / (Y1 - Y0)
        gy = max(0.0, 1 - ty) ** 1.35
        n = float(Q.vnoise(np.array([[x * 2.1, y * 2.1, 3.3]]))[0]) - 0.5
        return max(0.0, H * fx * gy * (1 + 0.25 * n))
    grid = []
    for i in range(nx):
        x = -X + 2 * X * i / (nx - 1)
        sx = x / X
        # a kidney footprint: the front edge bulges out in the middle and a little dip off
        # centre, the ends tuck back to the wall
        reach = 0.32 + 0.68 * max(0.0, 1 - sx * sx) ** 0.5 * (1 - 0.12 * math.exp(-((sx - 0.35) / 0.2) ** 2))
        col = []
        for j in range(ny):
            y = Y0 + (Y1 - Y0) * j / (ny - 1) * reach
            z = 0.0 if (i in (0, nx - 1) or j == ny - 1) else h(x, Y0 + (Y1 - Y0) * j / (ny - 1))
            col.append(bm.verts.new((x, y, z)))
        grid.append(col)
    top = A.part("sand", pattern="sand", edge_light=0.15, top_light=0.3, jitter=0.0, ao_floor=0.6, smooth_angle=80.0)
    for i in range(nx - 1):
        for j in range(ny - 1):
            q = [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
            gam._face(bm, q, (0, 0, 1))
    A.claim(top)
    backp = A.part("sand", pattern="sand", edge_light=0.0, top_light=0.0, jitter=0.0, uv_scale=0.3)
    for i in range(nx - 1):
        a, b = grid[i][0], grid[i + 1][0]
        if a.co.z < 1e-5 and b.co.z < 1e-5:
            continue
        fl = [bm.verts.new((a.co.x, Y0, 0.0)), bm.verts.new((b.co.x, Y0, 0.0))]
        gam._face(bm, [fl[0], fl[1], b, a], (0, -1, 0))
    A.claim(backp)
    for k, (cx, cy, rz, sz) in enumerate(((0.8, 0.32, 25, 0.24), (-0.95, 0.22, -35, 0.18))):
        chip = sand_part(A, seed=10 + k, edge_light=0.5)        # two worn, rounded stone chips
        A.lathe(chip, [(sz * 0.5, 0.0), (sz * 0.46, sz * 0.18), (sz * 0.28, sz * 0.34), (0.0, sz * 0.4)], n=6,
                cap_bottom=False, matrix=T((cx, cy, 0.0)) @ Rz(rz) @ Dg(1.3, 0.9, 1.0))
    for v in A.bm.verts:
        if v.co.z < 0.0:
            v.co.z = 0.0
    A.extra["wall_side"] = "back (Blender -Y, Roblox +Z): the high edge goes flush against the wall"
    return A

# ----------------------------------------------------------------- sand trickle


def build_SandTrickle():
    A = asset_for("SandTrickle")
    # a dark notch in a mortar joint, one continuous flat ribbon of pale falling sand that
    # leaves the wall, drops and widens into a low cone of sand pressed against the wall foot
    notch = sand_part(A, style="sandshade", seed=1, edge_light=0.0, top_light=0.0, blot=0.0)
    npts = [(-0.2, 3.04), (-0.08, 3.0), (0.04, 2.93), (0.16, 3.0), (0.28, 3.04), (0.16, 3.09), (0.04, 3.08),
            (-0.08, 3.09)]
    A.prism(notch, [(x, 0.0, z) for x, z in npts], (0, 0.015, 0), skip_back=True)
    sandk = dict(pattern="sand", edge_light=0.2, top_light=0.35, jitter=0.0, ao_floor=0.6, smooth_angle=80.0)
    lip = A.part("sand", uv="prim", seed=2, **sandk)
    A.lathe(lip, [(0.12, 0.0), (0.07, 0.035), (0.0, 0.055)], n=6, cap_bottom=False,
            matrix=T((0.04, 0.05, 2.93)) @ Dg(1.5, 0.7, 1.0))
    stream = A.part("sand", uv="prim", seed=3, streaks=7.0, **dict(sandk, pattern="sandfall", edge_light=0.0,
                                                                    top_light=0.0, ao_floor=0.9, smooth_angle=85.0))
    # it pours OUT of the joint in an arc, then falls and fans wider as it drops (a curtain
    # of grains, not a rod), into a broad low heap
    yc = 0.3
    path = [(0.04, 0.06, 2.97), (0.04, 0.16, 2.93), (0.04, 0.25, 2.8), (0.04, 0.29, 2.55), (0.04, yc, 2.1),
            (0.04, yc, 1.55), (0.04, yc, 1.0), (0.04, yc, 0.55), (0.04, yc, 0.3)]
    rad = [0.04, 0.042, 0.045, 0.05, 0.058, 0.072, 0.095, 0.13, 0.17]
    fs = A.tube(stream, path, rad, n=6, phase=math.pi / 2)
    for v in verts_of(fs):                     # flat: wide toward the room, thin front to back
        v.co.x = 0.04 + (v.co.x - 0.04) * 1.3
        if v.co.z < 2.6:
            v.co.y = yc + (v.co.y - yc) * 0.3
    pile = A.part("sand", uv="prim", seed=4, **dict(sandk, smooth_angle=89.0, edge_light=0.1))
    fs = A.lathe(pile, [(0.62, 0.0), (0.52, 0.06), (0.36, 0.17), (0.18, 0.3), (0.06, 0.36), (0.0, 0.37)], n=10,
                 cap_bottom=False, matrix=T((0.04, yc - 0.05, 0.0)) @ Dg(1.0, 0.85, 1.0))
    for v in verts_of(fs):                     # an irregular, soft heap
        n_ = float(Q.vnoise(np.array([[v.co.x * 3.0, v.co.y * 3.0, 1.7]]))[0]) - 0.5
        if v.co.z < 0.01:
            dx, dy = v.co.x - 0.04, v.co.y - (yc - 0.05)
            v.co.x = 0.04 + dx * (1 + 0.35 * n_)
            v.co.y = (yc - 0.05) + dy * (1 + 0.35 * n_)
        else:
            v.co.z = max(0.0, v.co.z * (1 + 0.25 * n_))
    flatten_to_wall(A, fs)
    for v in A.bm.verts:
        if v.co.z < 0.0:
            v.co.z = 0.0

    def paint_fn(asset, ctx):
        pid = ctx["pid"]
        mc = pid == notch["id"]
        repaint(ctx, mc, np.full(int(mc.sum()), 0.92), "#3E2410", SHADE)
        ms = pid == stream["id"]                 # the falling sand a step paler than the pile
        repaint(ctx, ms, np.full(int(ms.sum()), 0.45), "#F0D49A", SAND)
    A.extra["paint_fn"] = paint_fn
    A.extra["foot_note"] = "the bbox bottom is the pile's base: set it on the floor or a ledge"
    return A

# ----------------------------------------------------------------- small cacti


def ribbed(A, part, prof, n, cx, cy, deep=0.82):
    fs = A.lathe(part, prof, n=n, center=(cx, cy), cap_bottom=False)
    ph = math.pi / n
    for v in verts_of(fs):
        dx, dy = v.co.x - cx, v.co.y - cy
        r = math.hypot(dx, dy)
        if r < 1e-5:
            continue
        k = int(round((math.atan2(dy, dx) - ph) / (2 * math.pi / n))) % n
        if k % 2 == 1:
            v.co.x = cx + dx * deep
            v.co.y = cy + dy * deep
    part.update(cx=cx, cy=cy, ribs=n // 2, rib_phase=ph)
    return fs


def build_Cactus_Small():
    A = asset_for("Cactus_Small")
    mound = A.part("sand", uv="prim", pattern="sand", edge_light=0.1, top_light=0.3, jitter=0.0, ao_floor=0.55,
                   smooth_angle=80.0)
    A.lathe(mound, [(0.6, 0.0), (0.48, 0.07), (0.26, 0.12), (0.0, 0.135)], n=8, cap_bottom=False,
            matrix=Dg(1.12, 0.85, 1.0))
    ck = dict(pattern="cactus", edge_light=0.35, top_light=0.3, jitter=0.06, ao_floor=0.5, smooth_angle=55.0)
    tall = A.part("cactus", uv="prim", seed=1, **ck)
    ribbed(A, tall, [(0.15, 0.05), (0.17, 0.42), (0.165, 0.82), (0.12, 1.0), (0.0, 1.08)], 8, -0.05, 0.0)
    for k, pts in enumerate(([(0.06, 0.0, 0.44), (0.26, 0.0, 0.49), (0.32, 0.0, 0.64), (0.32, 0.0, 0.8)],
                             [(-0.16, 0.0, 0.34), (-0.3, 0.0, 0.38), (-0.35, 0.0, 0.5), (-0.35, 0.0, 0.62)])):
        arm = A.part("cactus", uv="prim", seed=2 + k, rib_from_aux=True, ribs=3, **ck)
        A.tube(arm, pts, [0.085, 0.08, 0.078, 0.074] if k == 0 else [0.07, 0.066, 0.064, 0.06], n=5, tip=0.045)
    barrel = A.part("cactus", uv="prim", seed=4, **ck)
    ribbed(A, barrel, [(0.15, 0.06), (0.2, 0.15), (0.19, 0.27), (0.11, 0.36), (0.0, 0.39)], 8, 0.4, 0.2)
    tiny = A.part("cactus", uv="prim", seed=5, **ck)
    ribbed(A, tiny, [(0.08, 0.06), (0.09, 0.2), (0.0, 0.32)], 6, -0.4, 0.18)
    bud = A.part("flower", uv="prim", pattern="metal", edge_light=0.5, top_light=0.4, jitter=0.0, ao_floor=0.6,
                 height_grad=False)
    A.lathe(bud, [(0.05, 0.37), (0.075, 0.41), (0.0, 0.46)], n=5, center=(0.4, 0.2), cap_bottom=False)
    return A

# ----------------------------------------------------------------- set pipeline


def pivot_shift(A):
    ob = A.obj
    lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
    c = [(lo[i] + hi[i]) / 2 for i in range(3)]
    if A.pivot == "wall":
        return Vector((-c[0], -lo[1], -c[2]))
    if A.pivot == "ceiling":
        return Vector((-c[0], -c[1], -hi[2]))
    return Vector((-c[0], -c[1], -lo[2]))


def shared_material(path, name="M_HelionDecor"):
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


def block_wall_mat(name="_wall_blocks", c1="#D7AE68", c2="#CDA25C", mortar="#A06E3C", axes="xz", w=4.0, h=2.0):
    """Sandstone blocks on the world grid (the zone 2 wall texture stand-in, review only)."""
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
    br.inputs["Mortar Size"].default_value = 0.05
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
    bg.inputs["Color"].default_value = (*Q.lin("#6A6070"), 1)
    bg.inputs["Strength"].default_value = 0.9
    for nm, en, rot, col in (("_sun", 3.0, (42, 0, 215), (1.0, 0.94, 0.84)),
                             ("_fill", 0.9, (60, 0, 150), (0.8, 0.84, 1.0))):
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


def render_prop(A, path, res=720):
    """Two tiles: three-quarter (the brief's view) and front, on a sandstone stage."""
    sc = bpy.context.scene
    ob = A.obj
    stage_world()
    lo = Vector([min(v.co[i] for v in ob.data.vertices) for i in range(3)])
    hi = Vector([max(v.co[i] for v in ob.data.vertices) for i in range(3)])
    c = (lo + hi) / 2
    ext = hi - lo
    big = max(ext) + 4.0
    props = []
    if A.pivot == "wall":
        props.append(make_plane("_bd", (big * 2, big * 2), (c.x, -0.004, c.z), (math.radians(90), 0, 0),
                                block_wall_mat()))
    elif A.pivot == "floor":
        props.append(make_plane("_bd", (big * 3, big * 3), (c.x, c.y, -0.004), (0, 0, 0),
                                block_wall_mat("_pavers", "#D8B474", "#CFAA6A", "#A57C48", "xy", 4.0, 4.0)))
        props.append(make_plane("_bd2", (big * 3, big * 2), (c.x, lo.y - 1.2, c.z + big * 0.5),
                                (math.radians(90), 0, 0), block_wall_mat()))
    else:
        props.append(make_plane("_bd", (big * 3, big * 3), (c.x, c.y, 0.004), (math.radians(180), 0, 0),
                                _mat("_ceil", "#B98A52")))
        props.append(make_plane("_bd2", (big * 3, big * 3), (c.x, lo.y - 1.5, c.z), (math.radians(90), 0, 0),
                                block_wall_mat()))
    for o in sc.objects:
        if o.type == "MESH" and o not in props:
            o.hide_render = o is not ob
    if A.pivot == "ceiling":
        Lb = bpy.data.lights.new("_bounce", "SUN")
        Lb.energy = 1.6
        Lb.color = (1.0, 0.86, 0.66)
        lb = bpy.data.objects.new("_bounce", Lb)
        sc.collection.objects.link(lb)
        lb.rotation_euler = (math.radians(200), 0, math.radians(20))
        props.append(lb)
    cam_d = bpy.data.cameras.new("_cam")
    cam_d.lens = 50
    cam = bpy.data.objects.new("_cam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_x = sc.render.resolution_y = res
    rad = ext.length / 2 * 1.15
    el3 = {"wall": 14, "floor": 24, "ceiling": -18}[A.pivot]
    elf = {"wall": 4, "floor": 10, "ceiling": -8}[A.pivot]
    tiles = []
    tmp = os.path.join(os.path.dirname(path), "_tmp_%d.png" % os.getpid())
    for az, el in ((58, el3), (90, elf)):
        dist = rad / math.tan(math.radians(36) / 2) * 1.08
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


def build_set(names):
    t0 = time.time()
    gam.reset()
    assets = []
    for n in names:
        A = globals()["build_" + n]()
        A.build_object()
        A.rep0 = gam.mesh_report(A.obj)
        w = UV_WEIGHT.get(n, 1.0)
        if w != 1.0:
            uvl = A.obj.data.uv_layers["UVMap"].data
            arr = np.zeros(len(uvl) * 2)
            uvl.foreach_get("uv", arr)
            uvl.foreach_set("uv", arr * w)
        assets.append(A)
        print("BUILT", n, A.rep0)
    dens1 = Q.pack_shared(assets, margin=0.006)
    atlas = np.zeros((ATLAS, ATLAS, 3))
    hit_all = np.zeros((ATLAS, ATLAS), bool)
    cmap = np.zeros((ATLAS, ATLAS), np.int32)
    stats = {}
    for i, A in enumerate(assets):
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
    reports = []
    for A in assets:
        render_prop(A, os.path.join(KIT, "renders", A.name + ".png"))
    # exports point at the PRE-GRADED atlas (the one to upload, rule 49)
    mat.node_tree.nodes["atlas"].image = bpy.data.images.load(ATLAS_STUDIO, check_existing=False)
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
            atlas="atlas/HelionDecor_atlas_studio.png", atlas_render="atlas/HelionDecor_atlas.png",
            atlas_size=ATLAS, texel_density_px_per_stud=stats[A.name]["density"],
            atlas_texels=stats[A.name]["texels"], uv_self_overlap_texels=stats[A.name]["self_overlap_texels"],
            uv_clash_texels_with_other_props=stats[A.name]["clash_texels"],
            uv_in_range=bool(uvs.min() >= 0 and uvs.max() <= 1),
            mesh_report_quads=A.rep0, materials=len(ob.data.materials),
            render="renders/%s.png" % A.name,
            files={k: os.path.relpath(v, KIT).replace("\\", "/") for k, v in files.items()},
            notes=A.notes, what=BRIEFS[A.name]["what"],
        )
        if "light_point" in A.extra:
            rep["light_point_blender"] = [round(x, 4) for x in Vector(A.extra["light_point"]) + A.shift]
        if "niche_floor_design" in A.extra:
            rep["niche_floor_blender"] = [round(x, 4) for x in Vector(A.extra["niche_floor_design"]) + A.shift]
        for k in ("wall_side", "foot_note"):
            if k in A.extra:
                rep[k] = A.extra[k]
        with open(os.path.join(outdir, "build_report.json"), "w") as f:
            json.dump(rep, f, indent=2)
        reports.append(rep)
        print("HELION_DECOR_REPORT " + json.dumps(dict(name=A.name, tris=tris, budget=A.budget, dims=dims,
                                                       target=A.dims, density=rep["texel_density_px_per_stud"])))
    os.makedirs(os.path.join(KIT, "_qa"), exist_ok=True)
    with open(os.path.join(KIT, "_qa", "build_set.json"), "w") as f:
        json.dump(dict(seconds=round(time.time() - t0, 1), atlas=ATLAS, stats=stats,
                       atlas_coverage=round(float(hit_all.mean()), 4)), f, indent=2)
    print("SET_DONE %.1fs coverage %.3f" % (time.time() - t0, hit_all.mean()))
    return reports


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    build_set(argv or NAMES)
