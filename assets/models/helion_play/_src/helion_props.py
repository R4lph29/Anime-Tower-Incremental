"""helion_props.py -- the Helion Sands GAMEPLAY props (zone 2, docs/design/zone2-helion-sands.md
sections 2, 4.2, 4.3 and 5; concept art ui/concepts/zone2/03, 04 and 09).

    powershell -File run.ps1            (the whole set: one shared atlas)

Built the way assets/models/quais_decor/_src/decor_props.py builds the zone 1 decor (same
painter, same conventions), with one change: a prop can be a GROUP of separate meshes
(the incubator's glass, the stele's nine glyphs, the sun's nine rays), because the game
switches those meshes on their own (transparency, Neon). Every mesh is its own Asset,
every group shares one origin and is exported as one file holding its named meshes.

Conventions (decor_lib): 1 Blender unit = 1 stud, Z up, Blender +Y is the prop's FRONT
(Roblox -Z), a viewer in front sees Blender +X on his LEFT. Pivots: floor = bottom centre,
wall = back centre (back face on the wall plane).
"""
import sys, os, math, json, time
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
from mathutils.geometry import tessellate_polygon

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import helion_lib as Q  # noqa: E402
import gam  # noqa: E402
import grade as G  # noqa: E402
import glyphs as GL  # noqa: E402

KIT = Q.KIT
ATLAS = 1024           # Roblox downsizes images over 1024 on upload
ATLAS_RAW = os.path.join(KIT, "atlas", "HelionPlay_atlas.png")
ATLAS_STUDIO = os.path.join(KIT, "atlas", "HelionPlay_atlas_studio.png")
ATLAS_CLASS = os.path.join(KIT, "atlas", "HelionPlay_gradeclass.png")

T = Matrix.Translation


def Rx(d):
    return Matrix.Rotation(math.radians(d), 4, "X")


def Ry(d):
    return Matrix.Rotation(math.radians(d), 4, "Y")


def Rz(d):
    return Matrix.Rotation(math.radians(d), 4, "Z")


Z2Y = Rx(-90)          # lathe axis +Z -> +Y (out of a wall / toward the viewer)
OC = 1.0 / math.cos(math.pi / 8)      # octagon: circumradius per unit apothem

# ----------------------------------------------------------------- briefs (stage 0)
# dims: Blender axes (x width, y depth, z height) in studs, from the brief / design doc 5

GROUPS = {
    "Incubator": dict(
        meshes=["Incubator", "Incubator_Glass"], pivot="floor", pivot_ref=["Incubator"],
        dims=[5.0, 5.0, 8.0], budget=2500,
        what="Sandstorm incubator, room 110 (6 per room, 3 each side of the aisle). The glass is its own mesh.",
        style="octagonal sandstone base with lapis triangles and a gold ankh plaque in front, brass glass seat, "
              "four brass posts on the diagonals, brass cap with a cornice, a lapis band, a teal gem and a "
              "lapis dome with 8 brass ribs, stepped brass knob; a sand bed "
              "inside the glass for the tornado and the relic"),
    "Incubator_Cover": dict(
        meshes=["Incubator_Cover"], pivot="floor", pivot_ref=["Incubator"], dims=[5.6, 5.6, 6.9], budget=1400,
        what="Canvas cover draped over a LOCKED incubator (same origin as Incubator: place it on the same CFrame).",
        style="sand-beige canvas with 8 hanging folds (deepest over the posts), a pointed hem with a lapis "
              "stripe, a ridge over the cap and a bump over the knob, a rope tie under the cap and a brass "
              "padlock at the knot"),
    "FloorPlate_Red": dict(
        meshes=["FloorPlate_Red"], pivot="floor", pivot_ref=["FloorPlate_Red"], dims=[6.0, 6.0, 0.3], budget=600,
        what="OWNER RULE: not a button. A big flat round floor slab the player walks onto to collect the relics "
             "and relaunch the incubator.",
        style="red #E0322B face, flush, very low bevel, subtle engraved 8-ray sun, brass rim ring, nothing raised"),
    "SandTornado": dict(
        meshes=["SandTornado"], pivot="axis", pivot_ref=["SandTornado"], dims=[3.0, 3.0, 4.0], budget=600,
        what="Twisted sand funnel that runs inside the incubator glass (Studio may spin it about its Y axis).",
        style="one continuous funnel with two spiral ridges, an S-bent axis, a ragged flared lip, a swirling "
              "dark eye, a low uneven dust skirt and two loose sand ribbons; light sand #FFCF82 / #FFD45A with "
              "white wind lines"),
    "UpgradeBoard_Sun": dict(
        meshes=["UpgradeBoard_Sun"], pivot="wall", pivot_ref=["UpgradeBoard_Sun"], dims=[16.0, 1.0, 7.0],
        budget=1500,
        what="The room 110 upgrades board on the back wall, facing the entrance (rule 50): three EMPTY panels, "
             "the UI goes on top in Roblox.",
        style="brass frame with clipped corners, brass rim and dividers, teal gems, dark lapis-green panels, "
              "a winged sun disk on top with tiered teal feathers outlined in gold"),
    "SunStele": dict(
        meshes=["SunStele"] + ["SunStele_Glyph%d" % k for k in range(1, 10)], pivot="floor",
        pivot_ref=["SunStele"], dims=[8.6, 9.3, 12.0], budget=3000,
        what="Room 121 centrepiece: a carved stele with a 3 x 3 grid of glyph slots on a round stepped dais. "
             "Each glyph is its own mesh, lit by the game when bought.",
        style="sandstone, dark recessed slots with raised light glyphs (ankh scarab lotus / wing sun hourglass / "
              "waves pyramids eye), winged sun disk in the arch, lapis and gold triangle frieze on the plinth and "
              "the dais, a 4-step stair cut into the dais between two side blocks"),
    "SunRays_Wall": dict(
        meshes=["SunRays_Wall"] + ["SunRay%d" % k for k in range(1, 10)], pivot="wall",
        pivot_ref=["SunRays_Wall"] + ["SunRay%d" % k for k in range(1, 10)], dims=[13.2, 0.8, 7.6],
        budget=900,
        what="The sculpted rising sun on the wall above the stele; its nine rays are their own meshes, lit one "
             "by one with the glyphs (SunRayK with SunStele_GlyphK).",
        style="domed gold half disk in a smooth brass bevel ring, its flat base on the horizon line; nine "
              "broad bevelled wedge rays evenly fanned (the upright ones a little longer), unlit rays shaded "
              "sandstone #B9783F"),
}
# 2026-12-09: the owner removed the Sun Stele room (palier 121). Its two groups stay buildable
# by name (python ... -- SunStele SunRays_Wall) but are left out of the default build and the
# shared atlas; their last export is kept in _unused/ with the atlas it was painted on.
DROPPED = ("SunStele", "SunRays_Wall")
GROUP_NAMES = [g for g in GROUPS if g not in DROPPED]
MESH_BUDGET = {"Incubator": 2500, "Incubator_Glass": 400, "Incubator_Cover": 1400, "FloorPlate_Red": 600,
               "SandTornado": 600, "UpgradeBoard_Sun": 1500, "SunStele": 1800, "SunRays_Wall": 520}
for k in range(1, 10):
    MESH_BUDGET["SunStele_Glyph%d" % k] = 300
    MESH_BUDGET["SunRay%d" % k] = 40


def asset(name, group, pivot):
    A = Q.Asset(name, MESH_BUDGET[name], GROUPS[group]["dims"], notes=GROUPS[group]["style"], pivot=pivot)
    A.group = group
    return A

# ----------------------------------------------------------------- part helpers


def sand(A, **kw):
    d = dict(pattern="sandstone", edge_light=0.6, top_light=0.22, jitter=0.05, ao_floor=0.42)
    d.update(kw)
    return A.part(kw.pop("style", "sandstone"), **d)


def brass(A, **kw):
    d = dict(pattern="metal", edge_light=0.85, top_light=0.22, jitter=0.0, ao_floor=0.42, streak=0.35)
    d.update(kw)
    return A.part("hbrass", **d)


def lapis(A, **kw):
    d = dict(pattern="metal", edge_light=0.55, top_light=0.25, jitter=0.0, ao_floor=0.5)
    d.update(kw)
    return A.part("lapis", **d)


def faces_verts(fs):
    return list({v for f in fs for v in f.verts})


def gem(A, pos, size=0.22, depth=0.16, bezel=True, normal_rot=None):
    """Teal diamond gem on a +Y facing surface at pos (the surface point), with a brass
    diamond bezel behind it. normal_rot: optional 4x4 rotation about pos (gems on a round band)."""
    p = Vector(pos)
    M = T(p) @ (normal_rot or Matrix.Identity(4)) @ Z2Y
    if bezel:
        bz = brass(A, uv="prim", smooth_angle=0.0, streak=0.0, edge_light=0.9)
        A.lathe(bz, [(size * 1.55, -0.02), (size * 1.55, 0.05), (size * 1.3, 0.09)], n=4, phase=0.0,
                cap_bottom=False, cap_top=True, matrix=M)
    g = A.part("gemteal", uv="prim", pattern="flat", edge_light=0.9, top_light=0.5, jitter=0.0, ao_floor=0.8,
               height_grad=False, smooth_angle=0.0)
    z0 = 0.07 if bezel else 0.0
    A.lathe(g, [(size, z0), (size * 0.92, z0 + depth * 0.35), (0.0, z0 + depth)], n=4, phase=0.0,
            cap_bottom=False, cap_top=False, matrix=M)
    return g


def glyph_relief(A, part, fn, center, size, depth, normal=(0, 1, 0), up=(0, 0, 1), eps=0.0055):
    """Extrude a glyph outline (glyphs.py) from a surface: front cap + side walls, no back
    (it sits on the surface). Returns the loops' vertex count (for the log)."""
    n = Vector(normal).normalized()
    u = Vector(up)
    u = (u - n * u.dot(n)).normalized()
    right = u.cross(n)                 # the viewer's right when he faces the surface
    loops = GL.outline(fn, eps=eps)
    C = Vector(center)
    bm = A.bm

    def to3(p, d):
        return C + right * (float(p[0]) * size) + u * (float(p[1]) * size) + n * d
    front, back = [], []
    for L in loops:
        front.append([bm.verts.new(to3(p, depth)) for p in L])
        back.append([bm.verts.new(to3(p, 0.0)) for p in L])
    # fill each outer loop with the holes inside it (tessellate_polygon mis-fills several
    # separate islands passed at once)
    areas = [GL.area(L) for L in loops]
    sgn_outer = 1.0 if max(areas, key=abs) > 0 else -1.0
    outers = [i for i, a in enumerate(areas) if a * sgn_outer > 0]
    groups = {i: [i] for i in outers}
    for h, a in enumerate(areas):
        if a * sgn_outer > 0:
            continue
        host = [i for i in outers if GL.inside(loops[i], loops[h][0])]
        if host:
            groups[min(host, key=lambda i: abs(areas[i]))].append(h)
    a_tri = 0.0
    for gi in groups.values():
        flat = [[(float(p[0]), float(p[1]), 0.0) for p in loops[i]] for i in gi]
        vs = [v for i in gi for v in front[i]]
        for a, b, c in tessellate_polygon(flat):
            f = gam._face(bm, [vs[a], vs[b], vs[c]], n)
            a_tri += f.calc_area()
    for L, F_, B_ in zip(loops, front, back):
        m = len(L)
        mids = (L + np.roll(L, -1, axis=0)) / 2
        g = GL.grad(fn, mids)
        for k in range(m):
            k1 = (k + 1) % m
            out = right * float(g[k, 0]) + u * float(g[k, 1])
            gam._face(bm, [B_[k], B_[k1], F_[k1], F_[k]], out)
    A.claim(part)
    a_loops = sum(areas) * size * size
    return dict(loops=len(loops), verts=sum(len(L) for L in loops), cap_area=round(a_tri, 4),
                loop_area=round(abs(a_loops), 4))


def grid_plate(A, part, xs, zs, slots, y0, y1):
    """A raised front plate on a +Y wall with rectangular recesses: front quads on y1 for
    every non-slot cell, walls from each slot rim back to y0, and walls round the plate.
    Shared vertices, so the rims can be chamfered. Returns the rim edges."""
    bm = A.bm
    F = [[bm.verts.new((x, y1, z)) for z in zs] for x in xs]
    nx, nz = len(xs), len(zs)
    for i in range(nx - 1):
        for j in range(nz - 1):
            if (i, j) in slots:
                continue
            gam._face(bm, [F[i][j], F[i + 1][j], F[i + 1][j + 1], F[i][j + 1]], (0, 1, 0))
    rim = []
    for (i, j) in slots:
        c = Vector(((xs[i] + xs[i + 1]) / 2, y1, (zs[j] + zs[j + 1]) / 2))
        cs = [F[i][j], F[i + 1][j], F[i + 1][j + 1], F[i][j + 1]]
        bs = [bm.verts.new((v.co.x, y0, v.co.z)) for v in cs]
        for k in range(4):
            k1 = (k + 1) % 4
            mid = (cs[k].co + cs[k1].co) / 2
            gam._face(bm, [cs[k], cs[k1], bs[k1], bs[k]], c - mid)
            rim.append((cs[k], cs[k1]))
    ring = ([F[i][0] for i in range(nx)] + [F[nx - 1][j] for j in range(1, nz)]
            + [F[i][nz - 1] for i in range(nx - 2, -1, -1)] + [F[0][j] for j in range(nz - 2, 0, -1)])
    bs = [bm.verts.new((v.co.x, y0, v.co.z)) for v in ring]
    ctr = Vector(((xs[0] + xs[-1]) / 2, y1, (zs[0] + zs[-1]) / 2))
    for k in range(len(ring)):
        k1 = (k + 1) % len(ring)
        mid = (ring[k].co + ring[k1].co) / 2
        gam._face(bm, [ring[k], ring[k1], bs[k1], bs[k]], mid - ctr)
        rim.append((ring[k], ring[k1]))
    A.claim(part)
    edges = []
    for a, b in rim:
        e = bm.edges.get((a, b))
        if e is not None:
            edges.append(e)
    return edges

# ----------------------------------------------------------------- shared paint helpers


def frieze(col, cls, sel, u, t, period, line=0.07):
    """Lapis triangles pointing up between gold ones, gold lines top and bottom.
    u: coordinate along the band (studs), t: 0 at the band's bottom, 1 at its top."""
    if not sel.any():
        return
    ph = np.mod(u[sel] / period, 1.0)
    tt = t[sel]
    w = np.abs(ph - 0.5) * 2                        # 0 at the triangle axis, 1 between
    d = w - (1 - tt)                                # < 0 inside the up triangle
    lap = np.tile(Q.lin("#1F7A78"), (len(tt), 1)) * (0.9 + 0.1 * tt[:, None])
    gold = np.tile(Q.lin("#D4A537"), (len(tt), 1)) * (0.85 + 0.25 * tt[:, None])
    c = np.where((d < 0)[:, None], lap, gold)
    edge = 1 - Q.smooth(0.0, 0.06, np.abs(d))
    c = Q._mix(c, Q.lin("#8C6216"), edge * 0.8)
    band = (tt < line) | (tt > 1 - line)
    c = np.where(band[:, None], np.tile(Q.lin("#E2B444"), (len(tt), 1)), c)
    c = Q._mix(c, Q.lin("#8C6216"), (1 - Q.smooth(0.0, 0.025, np.minimum(np.abs(tt - line), np.abs(tt - 1 + line)))) * 0.7)
    col[sel] = c
    cls[sel] = np.where((d < 0) & ~band, 0, 2)


def feathers(col, cls, sel, s, d, fw=0.42, covert=0.3, slant=0.35, tier=0.32):
    """Wing feathers in tiers, the concept's look: a gold covert band with scallops along
    the top, then a row of short teal feathers, then the long teal flight feathers, every
    feather outlined in gold. s: distance along the span from the root (studs), d: depth
    below the wing's top edge (studs)."""
    if not sel.any():
        return
    ss, dd = s[sel], d[sel]
    k = len(ss)
    teal = np.tile(Q.lin("#1F7A78"), (k, 1))
    gold = np.tile(Q.lin("#E2B444"), (k, 1))
    t1 = (dd >= covert) & (dd < covert + tier)
    t2 = dd >= covert + tier
    # feather index along the span; the long row is offset half a feather and slants more
    q1 = (ss + (dd - covert) * slant * 0.5) / (fw * 0.75)
    q2 = (ss + (dd - covert - tier) * slant) / fw + 0.5
    q = np.where(t2, q2, q1)
    fr = q - np.floor(q)
    depth_in = np.where(t2, (dd - covert - tier) / 0.6, (dd - covert) / tier)
    c = teal * (0.85 + 0.35 * np.clip(depth_in, 0, 1))[:, None]          # lighter toward the tips
    c = Q._mix(c, Q.lin("#63C4BA"), (Q.smooth(0.55, 0.9, fr) * 0.25))      # a sheen on one side of each
    line = (np.minimum(fr, 1 - fr) < 0.09)
    c = np.where(line[:, None], gold, c)
    # covert band: gold with dark scallops
    sc = np.mod(ss / 0.26, 1.0)
    scal = np.abs(np.hypot((sc - 0.5) * 0.26, dd - covert * 0.15) - covert * 0.55) < 0.025
    cov = dd < covert
    cc = Q._mix(gold, Q.lin("#8C6216"), scal * 0.8)
    c = np.where(cov[:, None], cc, c)
    edge = (dd < 0.05) | (np.abs(dd - covert) < 0.03) | (np.abs(dd - covert - tier) < 0.025)
    c = np.where(edge[:, None], np.tile(Q.lin("#F2CF6A"), (k, 1)), c)
    col[sel] = c
    cls[sel] = np.where(cov | line | edge, 2, 0)

# ----------------------------------------------------------------- 1. incubator


INC = dict(base_top=1.46, seat_top=1.70, glass_r=1.98, glass_ri=1.92, glass_top=6.20, cap_bot=6.12,
           post_r=2.12, sand_top=2.05)


def build_Incubator():
    A = asset("Incubator", "Incubator", "floor")
    # --- octagonal sandstone base (flats face front/back/sides), brass top lip
    base = sand(A, uv="prim", smooth_angle=20.0, seed=1)
    prof = [(2.5, 0.0), (2.5, 0.24), (2.43, 0.31), (2.35, 0.31), (2.35, 1.17)]
    A.lathe(base, [(a * OC, z) for a, z in prof], n=8, phase=math.pi / 8, cap_bottom=False, cap_top=False)
    lip = brass(A, uv="prim", smooth_angle=20.0, streak=0.25, seed=2)
    prof = [(2.35, 1.17), (2.43, 1.17), (2.48, 1.22), (2.48, 1.38), (2.42, 1.46), (2.0, 1.46)]
    A.lathe(lip, [(a * OC, z) for a, z in prof], n=8, phase=math.pi / 8, cap_bottom=False, cap_top=False)
    # --- front plaque: brass frame, lapis plate, raised gold ankh
    ya = 2.35
    fr = brass(A, seed=3, streak=0.0)
    A.cbox(fr, (-0.74, ya - 0.04, 0.38), (0.74, ya + 0.08, 1.1), c=0.035, skip=("front",))
    pl = lapis(A, seed=4)
    A.cbox(pl, (-0.6, ya + 0.08, 0.47), (0.6, ya + 0.12, 1.01), c=0.02, skip=("front",))
    ank = A.part("hbrass", pattern="metal", edge_light=0.9, top_light=0.5, jitter=0.0, ao_floor=0.7, streak=0.2,
                 uv_scale=1.6)
    A.extra["ankh"] = glyph_relief(A, ank, GL.g_ankh, (0.0, ya + 0.12, 0.74), 0.64, 0.07)
    # --- brass glass seat and the sand bed inside
    seat = brass(A, uv="prim", seed=5)
    A.lathe(seat, [(2.24, 1.40), (2.24, 1.60), (2.17, 1.70), (INC["glass_r"], 1.70)], n=32,
            cap_bottom=False, cap_top=False)
    bed = A.part("sandgrain", uv="prim", pattern="sand", bands=2, twist=0.0, band_light=0.35, rise_light=0.0,
                 edge_light=0.0, top_light=0.25, jitter=0.0, ao_floor=0.7, height_grad=False, smooth_angle=70.0)
    A.lathe(bed, [(INC["glass_r"] - 0.01, 1.70), (1.84, 1.76), (1.3, 1.9), (0.6, 2.01), (0.0, INC["sand_top"])],
            n=24, cap_bottom=False, cap_top=False)
    # --- brass posts at the sides and the back diagonals (the front stays clear)
    posts = []
    for az in (45.0, 135.0, 225.0, 315.0):
        p = brass(A, seed=6, streak=0.45)
        r = INC["post_r"]
        fs = A.cbox(p, (r - 0.16, -0.16, 1.66), (r + 0.16, 0.16, INC["glass_top"] - 0.02), c=0.05,
                    skip=("top", "bottom"))
        bmesh.ops.transform(A.bm, matrix=Rz(az), verts=faces_verts(fs))
        tab = brass(A, seed=7, streak=0.2)
        fs = A.cbox(tab, (2.16, -0.24, 6.16), (2.38, 0.24, 6.86), c=0.04, skip=("left",))
        bmesh.ops.transform(A.bm, matrix=Rz(az), verts=faces_verts(fs))
        posts.append(az)
    # --- the cap: brass ring (with its underside, seen through the glass), lapis band, brass
    #     ring, lapis dome, brass knob
    under = brass(A, uv="prim", seed=8, streak=0.0, top_light=0.0, edge_light=0.3)
    A.lathe(under, [(0.0, INC["cap_bot"]), (INC["glass_r"], INC["cap_bot"])], n=32, cap_bottom=False, cap_top=False)
    ring1 = brass(A, uv="prim", seed=9)
    A.lathe(ring1, [(INC["glass_r"], INC["cap_bot"]), (2.22, INC["cap_bot"]), (2.30, 6.18), (2.30, 6.48),
                    (2.22, 6.54)], n=32, cap_bottom=False, cap_top=False)
    band = lapis(A, uv="prim", seed=10)
    A.lathe(band, [(2.22, 6.54), (2.22, 6.92)], n=32, cap_bottom=False, cap_top=False)
    ring2 = brass(A, uv="prim", seed=11)
    A.lathe(ring2, [(2.22, 6.92), (2.42, 6.95), (2.5, 7.02), (2.5, 7.1), (2.4, 7.16), (2.12, 7.19)], n=32,
            cap_bottom=False, cap_top=False)
    dome = lapis(A, uv="prim", seed=12, top_light=0.3)
    A.lathe(dome, [(2.12, 7.19), (1.92, 7.32), (1.6, 7.41), (1.0, 7.48), (0.62, 7.5)], n=32, cap_bottom=False,
            cap_top=False)
    knob = brass(A, uv="prim", seed=13, streak=0.3)
    A.lathe(knob, [(0.62, 7.5), (0.64, 7.6), (0.5, 7.66), (0.42, 7.7), (0.42, 7.74), (0.6, 7.78), (0.64, 7.86),
                   (0.58, 7.95), (0.36, 8.0), (0.0, 8.01)], n=16, cap_bottom=False, cap_top=False)
    gem(A, (0.0, 2.21, 6.73), size=0.17, depth=0.13)

    def paint_fn(asset, ctx):
        P, FN, pid, col, cls = ctx["P"], ctx["FN"], ctx["pid"], ctx["col"], ctx["cls"]
        # lapis triangles on the seven side faces of the base (the front one has the plaque)
        m = (pid == base["id"]) & (np.abs(FN[:, 2]) < 0.3) & (P[:, 2] > 0.33) & (P[:, 2] < 1.15)
        a = np.arctan2(FN[:, 1], FN[:, 0])
        k = np.mod(np.round((a - math.pi / 2) / (math.pi / 4)), 8)
        m &= k != 0
        ak = math.pi / 2 + k * math.pi / 4
        u = -np.sin(ak) * P[:, 0] + np.cos(ak) * P[:, 1]
        v = (P[:, 2] - 0.4) / 0.66
        tri = np.maximum(np.abs(u) / 0.56 - (1 - v), -v) * 0.5           # < 0 inside (base 1.12, height 0.66)
        tri = np.maximum(tri, v - 1)
        inside = m & (tri < -0.045)
        rim = m & (tri < 0.0) & ~inside
        lapc = np.tile(Q.lin("#1F7A78"), (len(col), 1)) * (0.85 + 0.25 * np.clip(v, 0, 1))[:, None]
        col[inside] = Q._mix(col[inside], lapc[inside], 0.95)
        col[rim] = np.tile(Q.lin("#E2B444"), (int(rim.sum()), 1))
        cls[inside] = 0
        cls[rim] = 2
        # a thin gold line round the base under the lip and above the foot
        for z0 in (0.36, 1.12):
            ln = (pid == base["id"]) & (np.abs(FN[:, 2]) < 0.3) & (np.abs(P[:, 2] - z0) < 0.025)
            col[ln] = np.tile(Q.lin("#D9A93C"), (int(ln.sum()), 1))
            cls[ln] = 2
        # brass dividers on the lapis band, between the gem and the post tabs
        mb = pid == band["id"]
        ang = np.arctan2(P[:, 1], P[:, 0])
        da = np.abs(np.angle(np.exp(1j * (ang * 8 - math.pi))))           # 0 at 22.5 + 45 k degrees
        dv = mb & (da < 8 * 0.075 / 2.22)                                  # 0.15 studs wide
        col[dv] = np.tile(Q.lin("#D4A537"), (int(dv.sum()), 1)) * 1.05
        cls[dv] = 2
        # eight brass ribs down the lapis dome (between them the posts' tabs), a brass ring at its foot
        rr = np.hypot(P[:, 0], P[:, 1])
        md = pid == dome["id"]
        ang = np.arctan2(P[:, 1], P[:, 0])
        dr = np.abs(np.angle(np.exp(1j * 8 * ang))) / 8 * rr            # studs from the nearest rib
        rib = md & (dr < 0.075) & (rr > 0.6)
        ring = md & (rr > 1.9)
        bc = np.tile(Q.lin("#CC9530"), (len(col), 1)) * (0.9 + 0.25 * np.clip(P[:, 2] - 7.2, 0, 0.3)[:, None] / 0.3)
        col[rib | ring] = bc[rib | ring]
        cls[rib | ring] = 2
        edge = md & (((dr > 0.075) & (dr < 0.1)) | ((rr > 1.87) & (rr < 1.9)))
        col[edge] = np.tile(Q.lin("#7A4E12"), (int(edge.sum()), 1))
        # the cap underside reads dark through the glass
        mu = pid == under["id"]
        col[mu] = col[mu] * 0.55
    A.extra["paint_fn"] = paint_fn
    A.extra["spots"] = dict(
        TornadoSpot=((0.0, 0.0, INC["sand_top"] - 0.05),
                     "SandTornado's origin (its base centre) goes here, inside the glass, sunk 0.05 in the sand"),
        RelicSpot=((0.0, 0.0, 3.7), "centre of the revealed relic, mid glass"),
        PriceTagSpot=((0.0, 0.0, 9.0), "above the knob (and above the cover's top, 8.2): the locked price / lock "
                                       "BillboardGui"),
        PlateHint=((0.0, 5.6, 0.0), "a suggestion only: FloorPlate_Red's centre 5.6 studs in front of the machine "
                                    "(the room layout decides)"),
    )
    return A


def build_Incubator_Glass():
    A = asset("Incubator_Glass", "Incubator", "floor")
    g = A.part("hglass", uv="prim", pattern="hglass", edge_light=0.0, top_light=0.0, jitter=0.0, ao_floor=1.0,
               height_grad=False, uv_scale=0.3, smooth_angle=80.0,
               streaks=((0.55, 0.04, 0.75), (2.59, 0.04, 0.75)))   # two thin bands, off the front
    r, ri, z0, z1 = INC["glass_r"], INC["glass_ri"], INC["seat_top"], INC["glass_top"]
    A.lathe(g, [(ri, z0), (r, z0), (r, z1), (ri, z1), (ri, z0)], n=32, cap_bottom=False, cap_top=False)
    return A


def build_Incubator_Cover():
    """Canvas thrown over a locked incubator: 8 hanging folds (the strongest over the four
    posts), the hem dipping into points that touch the base lip, cinched by a rope under
    the cap, a ridge over the cap's cornice, a bump over the knob, and a brass padlock
    hanging from the rope knot at the front."""
    A = asset("Incubator_Cover", "Incubator_Cover", "floor")
    cloth = A.part("canvas", uv="prim", pattern="cloth", edge_light=0.25, top_light=0.25, jitter=0.0, ao_floor=0.5,
                   fold_light=0.3, fold_dark=0.4, smooth_angle=70.0, seed=3, uv_scale=0.7)
    bm = A.bm
    n = 32
    # (z, base radius, fold amplitude): hem -> tie under the cap -> cornice ridge -> knob bump
    rows = [(1.62, 2.66, 0.16), (2.6, 2.6, 0.14), (3.8, 2.56, 0.11), (5.0, 2.52, 0.08), (5.9, 2.5, 0.05),
            (6.38, 2.43, 0.01), (6.75, 2.52, 0.02), (7.02, 2.62, 0.03), (7.26, 2.52, 0.03), (7.42, 2.2, 0.02),
            (7.57, 1.6, 0.02), (7.68, 1.02, 0.01), (7.93, 0.8, 0.0), (8.13, 0.48, 0.0), (8.19, 0.0, 0.0)]

    def fold(t):
        # ridges every 45 degrees (multiples of 45), the four over the posts (45 + 90 k) strongest
        return math.cos(8 * (t - math.pi / 4)) * (0.72 + 0.28 * math.cos(4 * (t - math.pi / 4)))
    ring = []
    for i, (z, R, amp) in enumerate(rows):
        if R <= 0:
            ring.append([bm.verts.new((0, 0, z))])
            continue
        rr = []
        for k in range(n):
            t = 2 * math.pi * k / n
            f = fold(t)
            rad = R + amp * f
            zz = z
            if i == 0:        # the hem dips into a point under every ridge, reaching the base lip
                rad += 0.04 * max(f, 0.0)
                zz = z - 0.26 * max(f, 0.0) ** 1.5 + 0.05 * max(-f, 0.0)
            rr.append(bm.verts.new((rad * math.cos(t), rad * math.sin(t), zz)))
        ring.append(rr)
    acc = [0.0]
    for (z0, r0, _), (z1, r1, _) in zip(rows[:-1], rows[1:]):
        acc.append(acc[-1] + math.hypot(z1 - z0, r1 - r0))
    circ = 2 * math.pi * 2.4
    for i in range(len(rows) - 1):
        a, b = ring[i], ring[i + 1]
        for k in range(n):
            j = (k + 1) % n
            u0, u1 = circ * k / n, circ * (k + 1) / n
            if len(b) == 1:
                gam._face(bm, [a[k], a[j], b[0]], ("from", (0, 0, rows[i][0] - 0.5)),
                          [(u0, acc[i]), (u1, acc[i]), ((u0 + u1) / 2, acc[i + 1])])
            else:
                mid_z = (rows[i][0] + rows[i + 1][0]) / 2
                gam._face(bm, [a[k], a[j], b[j], b[k]], ("from", (0, 0, mid_z)),
                          [(u0, acc[i]), (u1, acc[i]), (u1, acc[i + 1]), (u0, acc[i + 1])])
    # the lining at the hem (seen from low angles): a short inner band turned up
    hem = ring[0]
    inner = [bm.verts.new((v.co.x * 0.975, v.co.y * 0.975, v.co.z + 0.28)) for v in hem]
    for k in range(n):
        j = (k + 1) % n
        u0, u1 = circ * k / n, circ * (k + 1) / n
        gam._face(bm, [hem[k], hem[j], inner[j], inner[k]], Vector((-hem[k].co.x, -hem[k].co.y, 0)),
                  [(u0, -0.3), (u1, -0.3), (u1, -0.02), (u0, -0.02)])
    A.claim(cloth)
    tie = A.part("hrope", uv="prim", pattern="rope", edge_light=0.2, top_light=0.3, jitter=0.0, ao_floor=0.55,
                 twist=2.6, height_grad=False)
    A.ring(tie, (0, 0, 6.38), 2.45, 0.075, n_major=24, n_minor=4)
    # the knot at the front and two short tails either side of the padlock
    kx = Vector((0.0, 2.52, 6.38))
    A.sweep(tie, [kx + Vector((0.08, 0.02, 0.0)), kx + Vector((0.36, 0.08, -0.3)), kx + Vector((0.42, 0.1, -0.72))],
            0.06, n=4, cap0=False, cap1=True)
    A.sweep(tie, [kx + Vector((-0.08, 0.02, 0.0)), kx + Vector((-0.34, 0.08, -0.26)),
                  kx + Vector((-0.44, 0.1, -0.6))], 0.06, n=4, cap0=False, cap1=True)
    # the padlock: a brass body hanging on a shackle hooked over the rope
    lock = brass(A, seed=21, streak=0.3, edge_light=0.9)
    A.cbox(lock, (-0.3, 2.56, 5.5), (0.3, 2.8, 6.02), c=0.06, skip=("front",))
    shackle = brass(A, uv="prim", seed=22, streak=0.0, smooth_angle=60.0)
    A.ring(shackle, (0.0, 2.68, 6.06), 0.2, 0.055, n_major=10, n_minor=4, axis="Y")

    def paint_fn(asset, ctx):
        P, pid, col, cls, AO = ctx["P"], ctx["pid"], ctx["col"], ctx["cls"], ctx["AO"]
        m = pid == cloth["id"]
        # a darker hem band with a stitched line, and a faint lapis stripe above it
        z = P[:, 2]
        ang = np.arctan2(P[:, 1], P[:, 0])
        f = np.cos(8 * (ang - math.pi / 4)) * (0.72 + 0.28 * np.cos(4 * (ang - math.pi / 4)))
        zh = 1.62 - 0.26 * np.maximum(f, 0.0) ** 1.5 + 0.05 * np.maximum(-f, 0.0)
        dz = z - zh
        hemb = m & (dz < 0.3) & (dz > -0.05)
        col[hemb] = col[hemb] * 0.82
        st = m & (np.abs(dz - 0.34) < 0.02) & (np.mod(ang * 2.5 * 8, 1.0) < 0.55)
        col[st] = Q._mix(col[st], Q.lin("#6E5432"), 0.7)
        lap = m & (dz > 0.48) & (dz < 0.64)
        col[lap] = Q._mix(col[lap], np.tile(Q.lin("#2B7E78"), (int(lap.sum()), 1)) * (0.8 + 0.2 * AO[lap][:, None]), 0.8)
        cls[lap] = 0
        # fold shadows in the valleys between the ridges, lighter on the ridges
        side = m & (z < 6.3)
        w = np.clip((6.3 - z) / 4.5, 0, 1)
        col[side] = Q._mix(col[side], Q.lin("#A88A5A"), (np.clip(-f[side], 0, 1) * 0.45 * w[side]))
        col[side] = Q._mix(col[side], Q.lin("#F0DDB2"), (np.clip(f[side] - 0.6, 0, 1) * 0.5 * w[side]))
        # the inside of the hem (lining) a little darker
        inn = m & (np.sum(ctx["N"][:, :2] * P[:, :2], axis=1) < 0)
        col[inn] = col[inn] * 0.7
        # the keyhole on the padlock's face
        kl = (pid == lock["id"]) & (ctx["FN"][:, 1] > 0.9)
        kh = kl & ((np.hypot(P[:, 0], P[:, 2] - 5.8) < 0.07) |
                   ((np.abs(P[:, 0]) < 0.03) & (P[:, 2] < 5.8) & (P[:, 2] > 5.64)))
        col[kh] = np.tile(Q.lin("#3A240C"), (int(kh.sum()), 1))
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- 2. the red floor plate


def build_FloorPlate_Red():
    A = asset("FloorPlate_Red", "FloorPlate_Red", "floor")
    rim = brass(A, uv="prim", seed=1, streak=0.3, smooth_angle=40.0, top_light=0.0, edge_light=0.7)
    A.lathe(rim, [(3.0, 0.0), (3.0, 0.13), (2.95, 0.2), (2.72, 0.2), (2.66, 0.175)], n=40, cap_bottom=False,
            cap_top=False)
    red = A.part("red", uv="prim", pattern="flat", edge_light=0.35, top_light=0.1, jitter=0.0, ao_floor=0.8,
                 height_grad=False, smooth_angle=40.0, uv_scale=1.5)
    A.lathe(red, [(2.66, 0.175), (2.6, 0.16)], n=40, cap_bottom=False, cap_top=True)

    def paint_fn(asset, ctx):
        P, FN, pid, col, cls = ctx["P"], ctx["FN"], ctx["pid"], ctx["col"], ctx["cls"]
        m = (pid == red["id"]) & (FN[:, 2] > 0.9)
        x, y = P[:, 0], P[:, 1]
        r = np.hypot(x, y)
        a = np.arctan2(y, x)
        # a soft radial sheen: brighter centre, deeper red toward the rim
        col[m] = col[m] * (1.06 - 0.14 * Q.smooth(0.5, 2.6, r[m]))[:, None]
        # the engraved 8-ray sun: a disk ring, eight rays, an outer ring (subtle: darker red
        # grooves with a light lower lip, filled shapes only slightly darker)
        disk = r - 0.72
        seg = 2 * math.pi / 8
        aa = np.mod(a - math.pi / 2 + seg / 2, seg) - seg / 2
        long_ = np.mod(np.round((a - math.pi / 2) / seg), 2) == 0
        L = np.where(long_, 2.05, 1.7)
        w = 0.24 * (1 - np.clip((r - 0.95) / (L - 0.95), 0, 1))
        ray = np.maximum(np.abs(r * np.sin(aa)) - w, np.maximum(0.95 - r, r - L))
        ray = np.where(np.abs(aa) < seg / 2, ray, 9.0)
        outer = np.abs(r - 2.32) - 0.03
        fill = (np.minimum(disk, ray) < 0)
        groove = np.minimum(np.minimum(np.abs(disk), np.abs(ray)), outer + 0.03)
        gdark = 1 - Q.smooth(0.025, 0.05, groove)
        dark = Q.lin("#7E120E")
        col[m] = Q._mix(col[m], Q.lin("#B52520"), (fill[m] * (r[m] > 0.75) * 0.8))
        col[m] = Q._mix(col[m], Q.lin("#F0503A"), ((disk[m] < -0.08) * 0.8))
        col[m] = Q._mix(col[m], dark, gdark[m] * 0.8)
        gap = m & (r > 2.56)
        col[gap] = Q._mix(col[gap], dark, 0.75)
        lip = (1 - Q.smooth(0.0, 0.03, np.abs(groove - 0.055))) * (y < 0)
        col[m] = Q._mix(col[m], Q.lin("#FF8A6E"), (lip[m] * 0.35))
    A.extra["paint_fn"] = paint_fn
    A.extra["spots"] = dict(StepZone=((0.0, 0.0, 0.2), "top centre of the red face; the touch zone is the whole "
                                                        "5.3-stud red disk (radius 2.66)"))
    return A

# ----------------------------------------------------------------- 3. the sand tornado


def build_SandTornado():
    """One continuous twisted funnel, no ledges: rings of 12 whose vertices ride two spiral
    ridges (the sand streams), the axis bending so the mouth leans 0.3 stud sideways, a
    flared ragged lip, a low uneven dust skirt at the foot, and two loose sand ribbons
    circling the lower half. The origin is ON THE SPIN AXIS at the foot (pivot 'axis'), so
    Studio can spin it about its Y without it orbiting."""
    A = asset("SandTornado", "SandTornado", "axis")
    H, n = 3.95, 12

    def R(z):
        t = max(z, 0.0) / H
        return 0.2 + 1.12 * t * (0.45 + 0.55 * t)

    def axis(z):
        t = max(z, 0.0) / H
        return Vector((0.42 * t * t - 0.16 * math.sin(math.pi * t), 0.12 * math.sin(math.pi * t), 0.0))
    body = A.part("sandgrain", uv="prim", pattern="swirl", bands=2, twist=0.95, lines=3.0, line_light=0.8,
                  band_dark=0.18, edge_light=0.4, top_light=0.3, jitter=0.0, ao_floor=0.72, height_grad=False,
                  smooth_angle=75.0, seed=40)
    bm = A.bm
    zs = [0.18, 0.5, 0.85, 1.25, 1.65, 2.05, 2.45, 2.85, 3.2, 3.52, 3.76, H - 0.08]
    rings = []
    for i, z in enumerate(zs):
        c = axis(z)
        rr = []
        for k in range(n):
            t = 2 * math.pi * k / n
            # two spiral ridges climbing round the funnel: a sawtooth in (angle - twist * z)
            ph = ((t * 2 - z * 2.6) / (2 * math.pi)) % 1.0
            ridge = 0.22 * (ph ** 2.2) - 0.07
            rad = R(z) * (1 + ridge)
            if i == len(zs) - 1:       # the ragged flared lip
                rad = R(z) * (1.1 + 0.05 * math.sin(5 * t + 0.7) + 0.03 * math.sin(9 * t))
            zz = z + (0.08 * math.sin(3 * t + 1.1) + 0.04 * math.sin(7 * t) if i == len(zs) - 1 else 0.0)
            rr.append(bm.verts.new((c.x + rad * math.cos(t), c.y + rad * math.sin(t), zz)))
        rings.append(rr)
    acc = [0.0]
    for z0, z1 in zip(zs[:-1], zs[1:]):
        acc.append(acc[-1] + math.hypot(z1 - z0, R(z1) - R(z0)))
    circ = 2 * math.pi * 0.9
    for i in range(len(zs) - 1):
        a, b = rings[i], rings[i + 1]
        cz = (axis(zs[i]) + axis(zs[i + 1])) / 2
        for k in range(n):
            j = (k + 1) % n
            u0, u1 = circ * k / n, circ * (k + 1) / n
            gam._face(bm, [a[k], a[j], b[j], b[k]], ("from", (cz.x, cz.y, (zs[i] + zs[i + 1]) / 2)),
                      [(u0, acc[i]), (u1, acc[i]), (u1, acc[i + 1]), (u0, acc[i + 1])])
    # the mouth: the lip rolls in and the funnel dips to a dark eye
    top = rings[-1]
    c = axis(H)
    mid = [bm.verts.new((c.x + (v.co.x - c.x) * 0.55, c.y + (v.co.y - c.y) * 0.55, H - 0.42)) for v in top]
    eye = bm.verts.new((c.x, c.y, H - 0.85))
    for k in range(n):
        j = (k + 1) % n
        gam._face(bm, [top[k], top[j], mid[j], mid[k]], (0, 0, 1),
                  [(top[k].co.x, top[k].co.y), (top[j].co.x, top[j].co.y), (mid[j].co.x, mid[j].co.y),
                   (mid[k].co.x, mid[k].co.y)])
        gam._face(bm, [mid[k], mid[j], eye], (0, 0, 1),
                  [(mid[k].co.x, mid[k].co.y), (mid[j].co.x, mid[j].co.y), (eye.co.x, eye.co.y)])
    A.claim(body)
    # the dust skirt: a low uneven disk round the foot (the bottom ring sits inside it)
    foot = A.part("sandgrain", uv="prim", pattern="swirl", bands=1, twist=1.6, lines=3.0, line_light=0.5,
                  band_dark=0.15, edge_light=0.3, top_light=0.35, jitter=0.0, ao_floor=0.75, height_grad=False,
                  smooth_angle=60.0, seed=49)
    m = 12
    outer, inner_ = [], []
    for k in range(m):
        t = 2 * math.pi * k / m
        ro = 1.2 + 0.12 * math.sin(3 * t + 0.4) + 0.06 * math.sin(7 * t)
        outer.append(bm.verts.new((ro * math.cos(t), ro * math.sin(t), 0.0)))
        inner_.append(bm.verts.new((0.62 * math.cos(t + 0.2), 0.62 * math.sin(t + 0.2),
                                    0.2 + 0.04 * math.sin(5 * t))))
    hub = bm.verts.new((0.0, 0.0, 0.26))
    for k in range(m):
        j = (k + 1) % m
        gam._face(bm, [outer[k], outer[j], inner_[j], inner_[k]], (0, 0, 1),
                  [(outer[k].co.x, outer[k].co.y), (outer[j].co.x, outer[j].co.y),
                   (inner_[j].co.x, inner_[j].co.y), (inner_[k].co.x, inner_[k].co.y)])
        gam._face(bm, [inner_[k], inner_[j], hub], (0, 0, 1),
                  [(inner_[k].co.x, inner_[k].co.y), (inner_[j].co.x, inner_[j].co.y), (0.0, 0.0)])
    A.claim(foot)
    # two loose sand ribbons circling the lower half, 0.3 stud out (double-sided strips)
    for w, (z0, z1, ph) in enumerate(((0.45, 2.1, 0.0), (1.05, 2.7, math.pi))):
        rib = A.part("sandgrain", uv="prim", pattern="swirl", bands=1, twist=2.0, lines=2.0, line_light=0.9,
                     band_dark=0.0, edge_light=0.0, top_light=0.35, jitter=0.0, ao_floor=0.85, height_grad=False,
                     smooth_angle=80.0, seed=60 + w)
        steps = 12
        lo_, hi_ = [], []
        for i in range(steps + 1):
            t = i / steps
            z = z0 + (z1 - z0) * t
            a = ph + t * 2 * math.pi * 1.05 + 0.4
            r = R(z) + 0.3
            c = axis(z)
            hw = 0.1 * math.sin(math.pi * (0.06 + 0.88 * t))
            lo_.append(Vector((c.x + r * math.cos(a), c.y + r * math.sin(a), z - hw)))
            hi_.append(Vector((c.x + r * math.cos(a), c.y + r * math.sin(a), z + hw)))
        for side in (1, -1):
            L = [bm.verts.new(p) for p in lo_]
            U = [bm.verts.new(p) for p in hi_]
            for i in range(steps):
                mid = (lo_[i] + lo_[i + 1]) / 2
                c = axis(mid.z)
                out = Vector((mid.x - c.x, mid.y - c.y, 0.0)) * side
                gam._face(bm, [L[i], L[i + 1], U[i + 1], U[i]], out,
                          [(i * 0.3, 0.0), ((i + 1) * 0.3, 0.0), ((i + 1) * 0.3, 0.25), (i * 0.3, 0.25)])
        A.claim(rib)
    A.extra["axis_note"] = "origin on the spin axis at the base; spin about the part's Y (Roblox up)"
    top_id = body["id"]

    def paint_fn(asset, ctx):
        P, N, pid, col = ctx["P"], ctx["N"], ctx["pid"], ctx["col"]
        # body: warm light sand, gold bands, white streaks (nothing darker than about #D9A050)
        mb = pid == top_id
        tz = np.clip(P[:, 2] / H, 0, 1)
        ax_x = 0.42 * tz ** 2 - 0.16 * np.sin(np.pi * tz)
        ax_y = 0.12 * np.sin(np.pi * tz)
        r = np.hypot(P[:, 0] - ax_x, P[:, 1] - ax_y)
        a = np.arctan2(P[:, 1] - ax_y, P[:, 0] - ax_x)
        ph = np.mod((a * 2 - P[:, 2] * 2.6) / (2 * math.pi), 1.0)
        base = np.tile(Q.lin("#FFCF82"), (len(P), 1))
        c = Q._mix(base, Q.lin("#FFD45A"), (Q.smooth(0.35, 0.7, ph) * 0.8))
        c = Q._mix(c, Q.lin("#E0A84E"), ((1 - Q.smooth(0.0, 0.12, ph)) * 0.7))
        c = Q._mix(c, Q.lin("#FFF6E2"), (Q.smooth(0.82, 0.95, ph) * 0.6))
        # thin wind lines wrapping round at a shallow angle (the spin)
        wl = np.mod(3 * (a + P[:, 2] * 3.2) / (2 * math.pi), 1.0)
        line = np.clip(1 - np.abs(wl - 0.5) / 0.07, 0, 1)
        c = Q._mix(c, Q.lin("#FFF3D6"), line * 0.75)
        c = Q._mix(c, Q.lin("#E8B058"), (1 - Q.smooth(0.0, 0.1, np.abs(wl - 0.62))) * 0.35)
        c = c * (0.86 + 0.14 * ctx["AO"][:, None])
        inner = mb & (P[:, 2] > H - 0.95) & (N[:, 2] > 0.25) & (r < R(H) * 0.8)
        sp = np.abs(np.sin(a + r * 5.5)) ** 6
        ci = Q._mix(np.tile(Q.lin("#D9A050"), (len(P), 1)), Q.lin("#FFE79E"), (sp * 0.6))
        c = np.where(inner[:, None], ci, c)
        col[mb] = c[mb]
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- 4. the upgrade board


BOARD = dict(W=16.0, H=5.4, cut=0.55, slab=0.45, rim0=0.45, rim1=0.62, panel1=0.5,
             px=7.15, pz0=0.78, pz1=4.62, div=0.22)


def wing_poly(x0, x1, z_root, z_tip_top, z_root_top, n_feathers=5, drop=0.95, sign=1):
    """One wing in the XZ plane (Blender), root at x0 (inner), tip at x1, pointing toward
    sign * X. Top edge a soft arc; the lower edge a row of feather points. Returns 2D (x, z)
    points counter-clockwise as seen from the front (+Y), and the top-edge sampler."""
    top = []
    for t in np.linspace(0, 1, 7):
        x = x0 + (x1 - x0) * t
        z = z_root_top + (z_tip_top - z_root_top) * t + 0.28 * math.sin(math.pi * t) - 0.12 * t * t
        top.append((x, z))
    low = []
    # lower edge from the tip back to the root, feather points hanging down-outward
    tip_low = (x1 - 0.1 * (x1 - x0) / abs(x1 - x0), top[-1][1] - 0.35)
    root_low = (x0, z_root)
    for i in range(n_feathers + 1):
        t = i / n_feathers
        bx = tip_low[0] + (root_low[0] - tip_low[0]) * t
        bz = tip_low[1] + (root_low[1] - tip_low[1]) * t
        low.append((bx, bz))
        if i < n_feathers:
            t2 = (i + 0.5) / n_feathers
            fx = tip_low[0] + (root_low[0] - tip_low[0]) * t2 + 0.18 * (x1 - x0) / abs(x1 - x0)
            fz = tip_low[1] + (root_low[1] - tip_low[1]) * t2 - drop * (0.55 + 0.45 * (1 - t2)) * 0.5
            low.append((fx, fz))
    pts = top + low[:-1] + [root_low]
    pts = [p for p in pts]

    def top_z(x):
        xs = [p[0] for p in top]
        zs = [p[1] for p in top]
        if xs[0] > xs[-1]:
            xs, zs = xs[::-1], zs[::-1]
        return np.interp(x, xs, zs)
    return pts, top_z


def build_UpgradeBoard_Sun():
    A = asset("UpgradeBoard_Sun", "UpgradeBoard_Sun", "wall")
    W2, H, c = BOARD["W"] / 2, BOARD["H"], BOARD["cut"]
    frame = brass(A, seed=1, streak=0.2, uv_scale=0.8, edge_light=0.9)
    poly = [(-W2 + c, 0, 0), (W2 - c, 0, 0), (W2, 0, c), (W2, 0, H - c), (W2 - c, 0, H), (-W2 + c, 0, H),
            (-W2, 0, H - c), (-W2, 0, c)]
    A.prism(frame, poly, (0, BOARD["slab"], 0), c=0.09, skip_back=True)
    # the middle of the frame's front lies behind the panels and the rim: open it (texels)
    fr = [f for f in A.bm.faces if f[A.L_pid] == frame["id"] + 1 and f.normal.y > 0.99]
    fr = max(fr, key=lambda f: f.calc_area())
    r = bmesh.ops.inset_region(A.bm, faces=[fr], thickness=0.56, depth=0.0, use_even_offset=True)
    for f in r["faces"]:
        f[A.L_pid] = frame["id"] + 1
    bmesh.ops.delete(A.bm, geom=[fr], context="FACES_ONLY")
    # dark panels (the UI surfaces) and the brass rim and dividers round them
    px, pz0, pz1, dv = BOARD["px"], BOARD["pz0"], BOARD["pz1"], BOARD["div"]
    pw = (2 * px - 2 * dv) / 3
    xs = [-px, -px + pw, -px + pw + dv, -px + 2 * pw + dv, -px + 2 * pw + 2 * dv, px]
    panels = []
    for k in range(3):
        x0, x1 = xs[2 * k], xs[2 * k + 1]
        pn = A.part("panel", pattern="flat", edge_light=0.0, top_light=0.0, jitter=0.0, ao_floor=0.45,
                    height_grad=False, uv_scale=0.35)
        A.cbox(pn, (x0, BOARD["slab"] - 0.02, pz0), (x1, BOARD["panel1"], pz1), skip=("front",))
        panels.append(((x0 + x1) / 2, (pz0 + pz1) / 2, x1 - x0, pz1 - pz0))
    rw = 0.28
    rim = brass(A, seed=2, streak=0.3)
    y0, y1 = BOARD["slab"] - 0.02, BOARD["rim1"]
    A.cbox(rim, (-px - rw, y0, pz1), (px + rw, y1, pz1 + rw), c=0.035, skip=("front",))
    A.cbox(rim, (-px - rw, y0, pz0 - rw), (px + rw, y1, pz0), c=0.035, skip=("front",))
    A.cbox(rim, (-px - rw, y0, pz0), (-px, y1, pz1), c=0.035, skip=("front", "top", "bottom"))
    A.cbox(rim, (px, y0, pz0), (px + rw, y1, pz1), c=0.035, skip=("front", "top", "bottom"))
    for k in (1, 3):
        A.cbox(rim, (xs[k], y0, pz0), (xs[k + 1], y1 - 0.02, pz1), c=0.03, skip=("front", "top", "bottom"))
    zc = (pz0 + pz1) / 2
    for k in (1, 3):
        gem(A, ((xs[k] + xs[k + 1]) / 2, y1 - 0.02, zc), size=0.2, depth=0.15)
    for sx in (-1, 1):
        gem(A, (sx * (px + rw + (W2 - px - rw) / 2), BOARD["slab"], zc), size=0.22, depth=0.16)
    # the winged sun disk on top: two wings rising from behind the frame, the disk in front
    zd = H + 0.35
    wings = []
    for sgn in (1, -1):
        pts, topz = wing_poly(sgn * 0.6, sgn * 5.9, H - 0.25, H + 1.3, H + 1.2, n_feathers=6, drop=0.8, sign=sgn)
        wp = A.part("hbrass", pattern="metal", edge_light=0.75, top_light=0.35, jitter=0.0, ao_floor=0.6, seed=4)
        poly = [(x, 0.06, z) for x, z in pts]               # front at 0.40: rises from behind the frame
        A.prism(wp, poly, (0, 0.34, 0), c=0.05, skip_back=True)
        wings.append((wp, sgn, topz))
    bez = brass(A, uv="prim", seed=5, streak=0.0, edge_light=0.9)
    sun = A.part("sungold", uv="prim", pattern="gold", edge_light=0.6, top_light=0.35, jitter=0.0, ao_floor=0.7,
                 height_grad=False)
    M = T((0.0, 0.36, zd)) @ Z2Y
    A.lathe(bez, [(1.02, 0.0), (1.02, 0.16), (0.94, 0.24), (0.88, 0.24)], n=24, cap_bottom=False, cap_top=False,
            matrix=M)
    A.lathe(sun, [(0.88, 0.24), (0.78, 0.4), (0.52, 0.53), (0.0, 0.58)], n=24, cap_bottom=False, cap_top=False,
            matrix=M)
    A.stamp("glint", (0.32, 0.36 + 0.52, zd + 0.32), (0, 1, 0), (0, 0, 1), 0.16, pids={sun["id"]}, depth=0.3,
            facing=0.4)

    def paint_fn(asset, ctx):
        P, FN, pid, col, cls = ctx["P"], ctx["FN"], ctx["pid"], ctx["col"], ctx["cls"]
        # gold inlay line round the frame front, 0.24 inside the clipped outline
        m = (pid == frame["id"]) & (FN[:, 1] > 0.9)
        x, z = np.abs(P[:, 0]), P[:, 2]
        d_side = W2 - x
        d_bot, d_top = z, H - z
        d_cut = (W2 + c - x - np.minimum(z, H - z)) / math.sqrt(2) + 0.0
        d = np.minimum.reduce([d_side, d_bot, d_top, d_cut + c * 0.0])
        line = m & (np.abs(d - 0.26) < 0.045)
        col[line] = np.tile(Q.lin("#D9A93C"), (int(line.sum()), 1))
        cls[line] = 2
        # wings: lapis and gold feathers
        for wp, sgn, topz in wings:
            mw = (pid == wp["id"]) & (FN[:, 1] > 0.9)
            if not mw.any():
                continue
            s = np.abs(P[:, 0]) - 0.6
            dd = topz(P[:, 0]) - P[:, 2]
            feathers(col, cls, mw, s, dd, fw=0.5, covert=0.34, slant=0.5, tier=0.34)
    A.extra["paint_fn"] = paint_fn
    A.extra["panels"] = panels
    A.extra["panel_face_y"] = BOARD["panel1"]
    return A

# ----------------------------------------------------------------- 5. the sun stele


STELE = dict(dais_r0=4.3, dais_r1=3.6, dais_h0=0.58, dais_h1=1.16, plinth_top=2.3, half_w=2.75, y_back=-0.6,
             y_front=0.45, y_plate=0.68, grid_x=2.5, grid_z0=3.15, bar=0.26, z_side=10.6, z_shoulder=11.1,
             z_top=11.95, zd=9.4)


def stele_grid():
    S = STELE
    gx, b = S["grid_x"], S["bar"]
    s = (2 * gx - 4 * b) / 3
    xs = [-gx]
    for k in range(3):
        xs += [xs[-1] + b, xs[-1] + b + s]
    xs.append(gx)
    zs = [S["grid_z0"]]
    for k in range(3):
        zs += [zs[-1] + b, zs[-1] + b + s]
    zs.append(zs[-1] + b)
    return xs, zs, s


def stele_outline():
    """The slab seen from the front (x, z): straight sides, a stepped top with a raised
    centre block that carries the gem (concept 04). From the bottom, up the +X side."""
    S = STELE
    hw, pt, zs_, zsh, zt = S["half_w"], S["plinth_top"], S["z_side"], S["z_shoulder"], S["z_top"]
    right = [(hw, zs_), (hw - 0.5, zsh), (1.3, zsh), (1.3, zsh + 0.45), (0.95, zt)]
    left = [(-x, z) for x, z in reversed(right)]
    return [(-hw, pt), (hw, pt)] + right + left


def poly_dist(x, z, poly):
    """Distance from points to a closed polygon's edges (2D)."""
    d = np.full(len(x), 1e9)
    for (x0, z0), (x1, z1) in zip(poly, poly[1:] + poly[:1]):
        ex, ez = x1 - x0, z1 - z0
        t = np.clip(((x - x0) * ex + (z - z0) * ez) / (ex * ex + ez * ez), 0, 1)
        d = np.minimum(d, np.hypot(x - x0 - t * ex, z - z0 - t * ez))
    return d


def build_SunStele():
    S = STELE
    A = asset("SunStele", "SunStele", "floor")
    # --- round stepped dais, and two front steps up to it
    dais = sand(A, uv="prim", seed=1, smooth_angle=50.0, tone_freq=0.5, uv_dir=[((0, 0, 1), 0.9, 0.5)])
    r0, r1, h0, h1 = S["dais_r0"], S["dais_r1"], S["dais_h0"], S["dais_h1"]
    A.lathe(dais, [(r0, 0.0), (r0, h0 - 0.08), (r0 - 0.08, h0), (r1, h0), (r1, h1 - 0.08), (r1 - 0.08, h1),
                   (0.0, h1)], n=32, cap_bottom=False, cap_top=False)
    # one stair cut into the front of the dais (4 risers of 0.29), between two side blocks
    steps = sand(A, seed=8, edge_light=0.7)
    q = h0 / 2
    prof = [(3.3, 0.0), (4.95, 0.0), (4.95, q), (4.45, q), (4.45, 2 * q), (3.95, 2 * q), (3.95, 3 * q),
            (3.45, 3 * q), (3.45, 4 * q), (3.3, 4 * q)]
    A.prism(steps, [(-1.3, y, z) for y, z in prof], (2.6, 0, 0), c=0.04, front_only=False)
    A.drop(lambda f: f[A.L_pid] == steps["id"] + 1 and f.normal.z < -0.9)
    cheek = sand(A, seed=9, edge_light=0.75)
    for sx in (1, -1):
        A.cbox(cheek, (min(sx * 1.3, sx * 1.72), 3.3, 0.0), (max(sx * 1.3, sx * 1.72), 5.05, 2 * q + 0.12), c=0.06,
               skip=("bottom",))
    # --- plinth
    plinth = sand(A, seed=2, uv_dir=[((0, -1, 0), 0.9, 0.4), ((0, 0, 1), 0.9, 0.6)])
    A.cbox(plinth, (-3.05, -0.85, h1 - 0.05), (3.05, 0.75, S["plinth_top"]), c=0.1, skip=("bottom",))
    # --- the stele slab with its stepped top (one prism, chamfered front and back)
    outline = stele_outline()
    slab = sand(A, seed=3, edge_light=0.65, uv_dir=[((0, -1, 0), 0.9, 0.45), ((1, 0, 0), 0.9, 0.7),
                                                    ((-1, 0, 0), 0.9, 0.7)])
    A.prism(slab, [(x, S["y_back"], z) for x, z in outline], (0, S["y_front"] - S["y_back"], 0), c=0.1,
            front_only=False)
    # --- the slot grid: a raised plate with nine recessed slots
    xs, zs, s = stele_grid()
    plate = sand(A, seed=4, edge_light=0.75)
    slots = {(i, j) for i in (1, 3, 5) for j in (1, 3, 5)}
    rim = grid_plate(A, plate, xs, zs, slots, S["y_front"], S["y_plate"])
    for f in A.chamfer(rim, 0.04):
        f[A.L_pid] = plate["id"] + 1
    # --- the winged sun disk above the grid
    zd = S["zd"]
    wings = []
    for sgn in (1, -1):
        pts, topz = wing_poly(sgn * 0.5, sgn * 2.3, zd - 0.42, zd + 0.62, zd + 0.42, n_feathers=4, drop=0.45,
                              sign=sgn)
        wp = A.part("hbrass", pattern="metal", edge_light=0.75, top_light=0.35, jitter=0.0, ao_floor=0.6, seed=6)
        A.prism(wp, [(x, S["y_front"] - 0.02, z) for x, z in pts], (0, 0.12, 0), c=0.03, skip_back=True)
        wings.append((wp, sgn, topz))
    bez = brass(A, uv="prim", seed=7, streak=0.0, edge_light=0.9)
    sun = A.part("sungold", uv="prim", pattern="gold", edge_light=0.6, top_light=0.35, jitter=0.0, ao_floor=0.7,
                 height_grad=False)
    M = T((0.0, S["y_front"] - 0.02, zd)) @ Z2Y
    A.lathe(bez, [(0.66, 0.0), (0.66, 0.12), (0.6, 0.18), (0.55, 0.18)], n=20, cap_bottom=False, cap_top=False,
            matrix=M)
    A.lathe(sun, [(0.55, 0.18), (0.47, 0.3), (0.3, 0.38), (0.0, 0.41)], n=20, cap_bottom=False, cap_top=False,
            matrix=M)
    # --- gems: the crown of the slab, and the plinth front between painted wings
    gem(A, (0.0, S["y_front"], (S["z_shoulder"] + S["z_top"]) / 2 + 0.02), size=0.22, depth=0.16)
    gem(A, (0.0, 0.75, 1.73), size=0.24, depth=0.17)

    def paint_fn(asset, ctx):
        P, FN, pid, col, cls, AO = ctx["P"], ctx["FN"], ctx["pid"], ctx["col"], ctx["cls"], ctx["AO"]
        x, z = P[:, 0], P[:, 2]
        # slot floors: shaded sandstone
        m = (pid == slab["id"]) & (FN[:, 1] > 0.9)
        inslot = np.zeros(len(P), bool)
        for i in (1, 3, 5):
            for j in (1, 3, 5):
                inslot |= (x > xs[i]) & (x < xs[i + 1]) & (z > zs[j]) & (z < zs[j + 1])
        sl = m & inslot
        col[sl] = Q._mix(col[sl], np.tile(Q.lin("#7A4A28"), (int(sl.sum()), 1)) * (0.75 + 0.3 * AO[sl][:, None]), 0.9)
        # a gold border line following the slab's outline, 0.24 inside it
        d = poly_dist(x, z, outline)
        ln = m & (np.abs(d - 0.24) < 0.04) & (z > S["plinth_top"] + 0.15)
        col[ln] = np.tile(Q.lin("#D9A93C"), (int(ln.sum()), 1))
        cls[ln] = 2
        # plinth front: lapis and gold wings either side of the gem, gold lines top and bottom
        mp = (pid == plinth["id"]) & (FN[:, 1] > 0.9)
        s_ = np.abs(x) - 0.42
        dd = 2.08 - z
        wing = mp & (s_ > 0) & (s_ < 2.35) & (dd > 0) & (dd < 0.66 * (1 - s_ / 2.7) + 0.08)
        feathers(col, cls, wing, s_, dd, fw=0.34, covert=0.16, slant=0.7, tier=0.2)
        for z0 in (1.27, 2.2):
            gl = mp & (np.abs(z - z0) < 0.03)
            col[gl] = np.tile(Q.lin("#D9A93C"), (int(gl.sum()), 1))
            cls[gl] = 2
        # dais risers: the triangle frieze all round, a gold line on each step edge
        md = (pid == dais["id"])
        side = md & (np.abs(FN[:, 2]) < 0.5)
        ang = np.arctan2(P[:, 1], P[:, 0])
        for zlo, zhi, rad in ((0.06, h0 - 0.1, r0), (h0 + 0.06, h1 - 0.1, r1)):
            sel = side & (z > zlo) & (z < zhi)
            frieze(col, cls, sel, ang * rad + 100.0, (z - zlo) / (zhi - zlo), 0.62)
        top = md & (FN[:, 2] > 0.9)
        rxy = np.hypot(P[:, 0], P[:, 1])
        for rad in (r0 - 0.24, r1 - 0.24):
            ln = top & (np.abs(rxy - rad) < 0.05)
            col[ln] = np.tile(Q.lin("#D9A93C"), (int(ln.sum()), 1))
            cls[ln] = 2
        # wings of the sun disk
        for wp, sgn, topz in wings:
            mw = (pid == wp["id"]) & (FN[:, 1] > 0.9)
            s2 = np.abs(x) - 0.5
            d2 = topz(x) - z
            feathers(col, cls, mw, s2, d2, fw=0.32, covert=0.24, slant=0.6, tier=0.24)
    A.extra["paint_fn"] = paint_fn
    return A


def build_glyphs():
    S = STELE
    xs, zs, s = stele_grid()
    out = []
    col_x = [(xs[5] + xs[6]) / 2, (xs[3] + xs[4]) / 2, (xs[1] + xs[2]) / 2]   # viewer's left (+X) first
    row_z = [(zs[5] + zs[6]) / 2, (zs[3] + zs[4]) / 2, (zs[1] + zs[2]) / 2]   # top row first
    for k, (gname, fn) in enumerate(GL.GLYPHS):
        name = "SunStele_Glyph%d" % (k + 1)
        A = asset(name, "SunStele", "floor")
        p = A.part("glyph", pattern="sandstone", edge_light=0.7, top_light=0.3, jitter=0.0, ao_floor=0.75,
                   uv_scale=1.3, seed=20 + k)
        cx, cz = col_x[k % 3], row_z[k // 3]
        info = glyph_relief(A, p, fn, (cx, S["y_front"], cz), s * 0.9, 0.15)
        A.extra["glyph"] = dict(index=k + 1, symbol=gname, centre=(cx, S["y_front"] + 0.075, cz), **info)
        A.extra["lit"] = True
        out.append(A)
    return out

# ----------------------------------------------------------------- 6. the sun on the wall


SUN_K = 1.2         # the whole wall sun, in the wall plane: the disk is a little wider than the stele
RAYS = dict(r_rim=2.85 * SUN_K, r_base=2.6 * SUN_K, r_mid=3.35 * SUN_K, long=5.2 * SUN_K, short=4.5 * SUN_K)


def build_SunRays_Wall():
    A = asset("SunRays_Wall", "SunRays_Wall", "wall")
    K = SUN_K
    disk = A.part("sungold", uv="prim", pattern="gold", edge_light=0.6, top_light=0.35, jitter=0.0, ao_floor=0.6,
                  height_grad=False, smooth_angle=50.0)
    rim = brass(A, uv="prim", seed=2, streak=0.0, smooth_angle=50.0, edge_light=0.9)
    rr = RAYS["r_rim"]
    # one half-lathe: a smooth brass bevel ring round a domed gold face; the flat bottom is
    # the lathe's own closed cut section (no shelf under it)
    prof = [(rr, 0.0), (rr, 0.2), (rr - 0.08, 0.3), (rr - 0.3, 0.34), (rr - 0.38, 0.36), (2.34 * K, 0.46),
            (1.85 * K, 0.6), (1.05 * K, 0.7), (0.0, 0.74)]
    A.lathe(disk, prof, n=32, arc=(math.pi, 2 * math.pi), cap_bottom=False, cap_top=False, matrix=Z2Y)
    for f in A.bm.faces:
        if f[A.L_pid] == disk["id"] + 1 and abs(f.normal.z) < 0.99:
            c = f.calc_center_median()
            f.normal_update()
            if math.hypot(c.x, c.z) > rr - 0.42:
                f[A.L_pid] = rim["id"] + 1
    A.stamp("glint", (0.9 * K, 0.66, 1.15 * K), (0, 1, 0), (0, 0, 1), 0.4, pids={disk["id"]}, depth=0.5,
            facing=0.3)

    def paint_fn(asset, ctx):
        P, pid, col, cls = ctx["P"], ctx["pid"], ctx["col"], ctx["cls"]
        m = pid == disk["id"]
        r = np.hypot(P[:, 0], P[:, 2]) / K
        a = np.arctan2(P[:, 2], P[:, 0])
        # a ring of short engraved rays on the disk face
        seg = math.pi / 12
        aa = np.mod(a + seg / 2, seg) - seg / 2
        ray = m & (r > 1.35) & (r < 2.2) & (np.abs(aa) * r < 0.045)
        col[ray] = Q._mix(col[ray], Q.lin("#A97514"), 0.55)
        ring = m & (np.abs(r - 1.28) < 0.05)
        col[ring] = Q._mix(col[ring], Q.lin("#A97514"), 0.6)
        # the flat underside (on the horizon line) in shade
        under = (pid == disk["id"]) & (ctx["FN"][:, 2] < -0.9)
        col[under] = col[under] * 0.6
    A.extra["paint_fn"] = paint_fn
    return A


def build_rays():
    """Nine broad flat-faced wedges fanned evenly behind the disk (their roots hide under its
    brass rim): a flat front face with bevelled sides, the centre ray 20 % longer. Unlit they
    are shaded sandstone (#B9783F); the game lights them gold. SunRay1 is the viewer's
    leftmost (+X, 10 degrees)."""
    out = []
    K = SUN_K
    rb = RAYS["r_rim"] - 0.35
    for k in range(9):
        name = "SunRay%d" % (k + 1)
        A = asset(name, "SunRays_Wall", "wall")
        deg = 10 + 20 * k
        a = math.radians(deg)
        d = Vector((math.cos(a), 0, math.sin(a)))
        sd = Vector((-math.sin(a), 0, math.cos(a)))
        L = 2.75 * K * (1 + 0.2 * max(0.0, math.cos(a - math.pi / 2)) ** 8)
        rt = RAYS["r_rim"] + L
        hw = 0.62 * K                       # half width at the root (1.2 * K wide where it leaves the rim)
        bev = 0.16 * K
        p = A.part("bronze", pattern="metal", edge_light=0.85, top_light=0.3, jitter=0.0, ao_floor=0.6,
                   uv_scale=1.2, seed=30 + k, smooth_angle=0.0)
        bm = A.bm

        def V(v, y):
            return bm.verts.new((v.x, y, v.z))
        ye, yt, ytip = 0.12, 0.46, 0.3
        tw = 0.2 * K                        # half width of the blunt tip
        L0, R0 = V(d * rb - sd * hw, 0.0), V(d * rb + sd * hw, 0.0)
        Le, Re = V(d * rb - sd * hw, ye), V(d * rb + sd * hw, ye)
        Lt, Rt = V(d * rb - sd * (hw - bev), yt), V(d * rb + sd * (hw - bev), yt)
        TL, TR = V(d * rt - sd * tw, ytip), V(d * rt + sd * tw, ytip)
        TL0, TR0 = V(d * rt - sd * tw, 0.0), V(d * rt + sd * tw, 0.0)
        ctr = d * ((rb + rt) / 2)
        out_c = ("from", (ctr.x, -1.0, ctr.z))
        gam._face(bm, [Lt, Rt, TR, TL], out_c)       # the flat front
        gam._face(bm, [Le, Lt, TL], out_c)           # bevels
        gam._face(bm, [Rt, Re, TR], out_c)
        gam._face(bm, [L0, Le, TL, TL0], -sd)        # side walls to the wall
        gam._face(bm, [Re, R0, TR0, TR], sd)
        gam._face(bm, [TL0, TL, TR, TR0], d)         # the blunt end
        A.claim(p)
        A.extra["ray"] = dict(index=k + 1, angle_deg=deg, length_studs=round(L, 3),
                              centre=tuple(d * ((RAYS["r_rim"] + rt) / 2) + Vector((0, 0.25, 0))))
        A.extra["lit"] = True
        out.append(A)
    return out

# ----------------------------------------------------------------- set pipeline


BUILDERS = {
    "Incubator": lambda: [build_Incubator(), build_Incubator_Glass()],
    "Incubator_Cover": lambda: [build_Incubator_Cover()],
    "FloorPlate_Red": lambda: [build_FloorPlate_Red()],
    "SandTornado": lambda: [build_SandTornado()],
    "UpgradeBoard_Sun": lambda: [build_UpgradeBoard_Sun()],
    "SunStele": lambda: [build_SunStele()] + build_glyphs(),
    "SunRays_Wall": lambda: [build_SunRays_Wall()] + build_rays(),
}


def bbox_of(obs):
    lo = [min(min(v.co[i] for v in o.data.vertices) for o in obs) for i in range(3)]
    hi = [max(max(v.co[i] for v in o.data.vertices) for o in obs) for i in range(3)]
    return lo, hi


def pivot_shift(pivot, obs):
    lo, hi = bbox_of(obs)
    c = [(lo[i] + hi[i]) / 2 for i in range(3)]
    if pivot == "wall":
        return Vector((-c[0], -lo[1], -c[2]))
    if pivot == "axis":                      # keep the authored spin axis (x = y = 0)
        return Vector((0.0, 0.0, -lo[2]))
    return Vector((-c[0], -c[1], -lo[2]))


def shared_material(path, name="M_HelionPlay"):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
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


def export_group(group, assets, outdir):
    """One file per group, holding the group's named meshes (Roblox imports them as one Model
    with one MeshPart per mesh)."""
    obs = []
    for A in assets:
        ob = A.obj
        me = ob.data
        if "UVm" in me.uv_layers:
            me.uv_layers.remove(me.uv_layers["UVm"])
        for a in ("pid", "edge"):
            if a in me.attributes:
                me.attributes.remove(me.attributes[a])
        ob.name = A.name
        me.name = A.name
        obs.append(ob)
    gam.select_only(obs, active=obs[0])
    fbx = os.path.join(outdir, group + ".fbx")
    objp = os.path.join(outdir, group + ".obj")
    glb = os.path.join(outdir, group + ".glb")
    bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, object_types={"MESH"},
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             axis_forward="-Z", axis_up="Y", use_mesh_modifiers=True,
                             mesh_smooth_type="OFF", path_mode="RELATIVE", embed_textures=False,
                             use_tspace=False, add_leaf_bones=False, bake_anim=False)
    bpy.ops.wm.obj_export(filepath=objp, export_selected_objects=True, export_materials=True,
                          path_mode="RELATIVE", forward_axis="NEGATIVE_Z", up_axis="Y",
                          export_triangulated_mesh=True, export_uv=True, export_normals=True,
                          apply_modifiers=True)
    bpy.ops.export_scene.gltf(filepath=glb, use_selection=True, export_format="GLB",
                              export_yup=True, export_apply=True)
    return dict(fbx=fbx, obj=objp, glb=glb)


def build_set(groups):
    import render_lib as RL
    t0 = time.time()
    gam.reset()
    assets, by_group = [], {}
    for g in groups:
        lst = BUILDERS[g]()
        by_group[g] = lst
        for A in lst:
            A.build_object()
            A.obj.name = A.name
            A.rep0 = gam.mesh_report(A.obj)
            assets.append(A)
            extra = {k: v for k, v in A.extra.items() if k in ("ankh", "glyph")}
            print("BUILT", A.name, A.rep0, extra)
    by_name = {A.name: A for A in assets}
    dens1 = Q.pack_shared(assets, margin=0.004)
    atlas = np.zeros((ATLAS, ATLAS, 3))
    hit_all = np.zeros((ATLAS, ATLAS), bool)
    cmap = np.zeros((ATLAS, ATLAS), np.int32)
    stats = {}
    for A in assets:
        ras = Q.rasterise(A.obj, ATLAS)
        ft = Q.face_tables(A.obj)
        with Q.solo(A.obj):
            ao, _ = Q.bake_ao(A.obj, ATLAS, samples=96)
            ed = Q.bake_edges(A.obj, ATLAS, samples=32)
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
    # one origin per group (the Cover takes the Incubator's)
    shifts = {}
    for g in groups:
        ref = [by_name[n].obj for n in GROUPS[g]["pivot_ref"] if n in by_name]
        if not ref:
            ref = [A.obj for A in by_group[g]]
        shifts[g] = pivot_shift(GROUPS[g]["pivot"], ref)
        for A in by_group[g]:
            A.shift = shifts[g]
            A.obj.data.transform(T(A.shift))
            A.obj.data.update()
    # review renders of each group (raw atlas)
    for g in groups:
        RL.render_group(g, GROUPS[g]["pivot"], [A.obj for A in by_group[g]],
                        os.path.join(KIT, "renders", g + ".png"))
    mat.node_tree.nodes["atlas"].image = bpy.data.images.load(ATLAS_STUDIO, check_existing=False)
    reports = []
    for g in groups:
        outdir = os.path.join(KIT, g)
        os.makedirs(outdir, exist_ok=True)
        lst = by_group[g]
        glo, ghi = bbox_of([A.obj for A in lst])
        meshes = []
        for A in lst:
            ob = A.obj
            lo, hi = bbox_of([ob])
            uvs = np.zeros(len(ob.data.loops) * 2)
            ob.data.uv_layers["UVMap"].data.foreach_get("uv", uvs)
            e = dict(name=A.name, tris=gam.tris(ob), budget=A.budget, under_budget=gam.tris(ob) <= A.budget,
                     bbox_min_blender=[round(x, 4) for x in lo], bbox_max_blender=[round(x, 4) for x in hi],
                     dims_blender_xyz=[round(hi[i] - lo[i], 3) for i in range(3)],
                     texel_density_px_per_stud=stats[A.name]["density"], atlas_texels=stats[A.name]["texels"],
                     uv_self_overlap_texels=stats[A.name]["self_overlap_texels"],
                     uv_clash_texels_with_other_meshes=stats[A.name]["clash_texels"],
                     uv_in_range=bool(uvs.min() >= 0 and uvs.max() <= 1), mesh_report_quads=A.rep0,
                     lit_by_game=bool(A.extra.get("lit")))
            if "glyph" in A.extra:
                gi = dict(A.extra["glyph"])
                gi["centre_blender"] = [round(x, 4) for x in Vector(gi.pop("centre")) + A.shift]
                e["glyph"] = gi
            if "ray" in A.extra:
                ri = dict(A.extra["ray"])
                ri["centre_blender"] = [round(x, 4) for x in Vector(ri.pop("centre")) + A.shift]
                e["ray"] = ri
            meshes.append(e)
        files = export_group(g, lst, outdir)
        rep = dict(group=g, pivot=GROUPS[g]["pivot"], pivot_ref=GROUPS[g]["pivot_ref"],
                   tris=sum(m["tris"] for m in meshes), budget=GROUPS[g]["budget"],
                   dims_blender_xyz=[round(ghi[i] - glo[i], 3) for i in range(3)],
                   target_dims_blender_xyz=GROUPS[g]["dims"],
                   bbox_min_blender=[round(x, 4) for x in glo], bbox_max_blender=[round(x, 4) for x in ghi],
                   atlas="atlas/HelionPlay_atlas_studio.png", atlas_render="atlas/HelionPlay_atlas.png",
                   atlas_size=ATLAS, meshes=meshes, render="renders/%s.png" % g,
                   files={k: os.path.relpath(v, KIT).replace("\\", "/") for k, v in files.items()},
                   what=GROUPS[g]["what"], style=GROUPS[g]["style"])
        head = lst[0]
        if "spots" in head.extra:
            rep["spots_blender"] = {k: dict(at=[round(x, 4) for x in Vector(p) + head.shift], what=w)
                                    for k, (p, w) in head.extra["spots"].items()}
        if "panels" in head.extra:
            y = head.extra["panel_face_y"] + head.shift.y
            rep["panels_blender"] = [dict(centre=[round(cx + head.shift.x, 4), round(y, 4), round(cz + head.shift.z, 4)],
                                          size_xz=[round(w, 4), round(h, 4)]) for cx, cz, w, h in head.extra["panels"]]
        with open(os.path.join(outdir, "build_report.json"), "w") as f:
            json.dump(rep, f, indent=2)
        reports.append(rep)
        print("HELION_PLAY_REPORT " + json.dumps(dict(group=g, tris=rep["tris"], budget=rep["budget"],
                                                      dims=rep["dims_blender_xyz"], target=rep["target_dims_blender_xyz"],
                                                      meshes={m["name"]: m["tris"] for m in meshes})))
    os.makedirs(os.path.join(KIT, "_qa"), exist_ok=True)
    with open(os.path.join(KIT, "_qa", "build_set.json"), "w") as f:
        json.dump(dict(seconds=round(time.time() - t0, 1), atlas=ATLAS, stats=stats,
                       atlas_coverage=round(float(hit_all.mean()), 4)), f, indent=2)
    print("SET_DONE %.1fs coverage %.3f" % (time.time() - t0, hit_all.mean()))
    return reports


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    build_set(argv or GROUP_NAMES)
