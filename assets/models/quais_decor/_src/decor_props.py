"""decor_props.py -- the Les Quais DECOR set: wall, ceiling and scatter props that
make the rooms feel lived-in (decor-direction.md sections 4 and 6, rule 55).

    blender -b --factory-startup -t 6 -P decor_props.py            (whole set)

The whole set is built in ONE Blender process because it shares ONE texture
atlas (one image upload): build every mesh, pack every prop's UV islands into
one square, bake and paint each prop into its own texels, pre-grade the atlas
for the place, render each prop, export each prop.

Same look as assets/models/quais_props (chunky, chamfered, painted edges, flat
colour areas) with fewer pieces. Sizes are studs (1 Blender unit = 1 stud).
Blender +Y is every prop's front (Roblox -Z). Pivots: see decor_lib.
"""
import sys, os, math, json, time
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import decor_lib as Q  # noqa: E402
import gam  # noqa: E402
import grade as G  # noqa: E402

KIT = Q.KIT
ATLAS = 1024           # Roblox downsizes images over 1024 on upload: 2048 would buy nothing
ATLAS_RAW = os.path.join(KIT, "atlas", "QuaisDecor_atlas.png")
ATLAS_STUDIO = os.path.join(KIT, "atlas", "QuaisDecor_atlas_studio.png")
ATLAS_CLASS = os.path.join(KIT, "atlas", "QuaisDecor_gradeclass.png")

T = Matrix.Translation


def Rx(d):
    return Matrix.Rotation(math.radians(d), 4, "X")


def Ry(d):
    return Matrix.Rotation(math.radians(d), 4, "Y")


def Rz(d):
    return Matrix.Rotation(math.radians(d), 4, "Z")


Z2Y = Rx(-90)          # lathe axis +Z -> +Y (out of the wall)
Z2X = Ry(90)           # lathe axis +Z -> +X (along the wall)

# ----------------------------------------------------------------- briefs (stage 0)
# dims: the brief's size in studs (its table, 'about'), Blender axes (x width, y depth out of
# the wall, z height); depth where the brief gives none is the design value

BRIEFS = {
    "Banner_Wall": dict(
        what="Indigo banner hung on a wall bay between two pilasters (one story group per bay).",
        dims=[3.0, 0.5, 7.0], budget=1200, pivot="wall",
        style="indigo #3D3880 cloth with a slight wave, turquoise #2ED6C8 border and our own anchor emblem, "
              "wood rod with brass finials on two iron hooks, turquoise tassel at the point"),
    "WallLantern": dict(
        what="Warm wall sconce, one on each side of a bay (rule 41: lamps on both sides, same light).",
        dims=[1.5, 1.6, 2.5], budget=1200, pivot="wall",
        style="indigo iron back plate, arm and curved brace, square lantern with warm glass #FFCF82, brass drop"),
    "HangingLantern": dict(
        what="Lantern on a short chain over the play zone (2 to 4 per room).",
        dims=[1.5, 1.5, 4.0], budget=1200, pivot="ceiling",
        style="iron ceiling rose, 4 iron chain links, big square lantern with warm glass, brass finial"),
    "CeilingBeam": dict(
        what="Wood ceiling beam, 8 studs, laid end to end in a grid every 8 to 12 studs.",
        dims=[8.0, 1.2, 1.2], budget=1200, pivot="ceiling",
        style="dark warm wood, chamfered bottom edges, two indigo iron straps with bolts; flush square ends"),
    "BeamBracket": dict(
        what="Iron bracket under a beam end where it meets a wall.",
        dims=[1.5, 1.5, 1.5], budget=300, pivot="wall",
        style="indigo iron: wall plate, seat with two cradle tabs for the 1.2 beam, diagonal strut, bolts"),
    "FishingNet_Wall": dict(
        what="Fishing net hung on two pegs, draped on a wall or a corner.",
        dims=[6.0, 0.7, 4.0], budget=1200, pivot="wall",
        style="hemp diamond-mesh net sagging from a top rope, four cork floats, one turquoise glass float"),
    "ShipWheel_Wall": dict(
        what="Ship's wheel mounted on a wall, a bay centrepiece.",
        dims=[3.0, 0.73, 3.0], budget=1200, pivot="wall",
        style="dark wood rim and spokes, light turned handles, brass hub cap, brass ring inlay and studs"),
    "OarsCrossed": dict(
        what="Two crossed oars resting on a peg, a bay centrepiece.",
        dims=[4.0, 0.66, 4.0], budget=1200, pivot="wall",
        style="warm wood oars, rope grip collars, turquoise painted blade tips, brass peg knob"),
    "BarnacleCluster_A": dict(
        what="Barnacle clump stuck on a wall (the role the reference's wall mushrooms play). Tight round clump.",
        dims=[1.2, 0.33, 1.0], budget=300, pivot="wall",
        style="low wide sand-grey barnacle volcanoes (2x wider than tall) in a few big plates, beige and "
              "teal-green mottling, a small teal-grey slit lid (no dark round crater), green-teal algae at the foot; "
              "a few large and many small, touching as one crusty patch"),
    "BarnacleCluster_B": dict(
        what="Barnacle clump, variant B: a diagonal run, small to big to small.",
        dims=[2.0, 0.34, 1.0], budget=300, pivot="wall",
        style="as BarnacleCluster_A"),
    "BarnacleCluster_C": dict(
        what="Barnacle clump, variant C: two big barnacles ringed by small ones.",
        dims=[1.6, 0.4, 1.4], budget=300, pivot="wall",
        style="as BarnacleCluster_A"),
    "SeaweedTuft": dict(
        what="Seaweed tuft hanging from a holdfast stuck on a wall, near the base course and corners.",
        dims=[1.0, 0.5, 2.0], budget=300, pivot="wall",
        style="five green blades with a midrib, dark at the root, light at the tips; dark green holdfast"),
    "CoralClump": dict(
        what="Coral clump on the floor, in a corner or at a wall foot.",
        dims=[2.5, 1.7, 2.1], budget=1200, pivot="floor",
        style="blue-grey rock, pink-orange branching corals, a teal brain coral, teal tube sponges"),
    "ShellCluster": dict(
        what="A few shells at a wall foot.",
        dims=[1.0, 0.8, 0.4], budget=300, pivot="floor",
        style="two cream-pink scallops with ribs, a cream turban shell with brown spiral bands, a small cowrie"),
}
NAMES = list(BRIEFS)


def asset_for(name):
    b = BRIEFS[name]
    return Q.Asset(name, b["budget"], b["dims"], notes=b["style"], pivot=b["pivot"])

# ----------------------------------------------------------------- shared pieces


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
    for k in range(nend + 1):                     # top arc, right to left
        a = math.pi * k / nend
        pts.append((rc * math.cos(a), hl + rc * math.sin(a)))
    for k in range(nend + 1):                     # bottom arc, left to right
        a = math.pi + math.pi * k / nend
        pts.append((rc * math.cos(a), -hl + rc * math.sin(a)))
    # drop the duplicated straight-run joints (k = nend of one arc meets k = 0 of the next)
    out = []
    for p in pts:
        if not out or (abs(out[-1][0] - p[0]) + abs(out[-1][1] - p[1])) > 1e-6:
            out.append(p)
    return out


def iron_part(A, **kw):
    d = dict(pattern="metal", edge_light=0.85, top_light=0.4, jitter=0.0, ao_floor=0.55)
    d.update(kw)
    return A.part("iron", **d)


def lantern(A, cx, cy, zb, s=1.0, seed=0):
    """Square lantern standing on zb (bottom of its base plate), the LampPost's language.
    Returns (glass centre, apex z)."""
    hw, gl = 0.42 * s, 0.42 * s          # posts centred on the glass corners, inside the plates
    zb1 = zb + 0.13 * s
    zt0 = zb1 + 1.0 * s
    zt1 = zt0 + 0.12 * s
    frame = iron_part(A, seed=2 + seed)
    A.cbox(frame, (cx - 0.5 * s, cy - 0.5 * s, zb), (cx + 0.5 * s, cy + 0.5 * s, zb1), c=0.035 * s)
    A.cbox(frame, (cx - 0.56 * s, cy - 0.56 * s, zt0), (cx + 0.56 * s, cy + 0.56 * s, zt1), c=0.035 * s)
    for sx in (-1, 1):
        for sy in (-1, 1):
            A.cbox(frame, (cx + sx * hw - 0.075 * s, cy + sy * hw - 0.075 * s, zb1 - 0.01),
                   (cx + sx * hw + 0.075 * s, cy + sy * hw + 0.075 * s, zt0 + 0.01), c=0.02 * s,
                   skip=("top", "bottom"))
    gz = (zb1 + zt0) / 2
    glass = A.part("glass", pattern="glass", glow_center=(cx, cy, gz), glow_r=0.6 * s, edge_light=0.0,
                   top_light=0.0, height_grad=False, ao_floor=1.0, jitter=0.0)
    A.cbox(glass, (cx - gl, cy - gl, zb1), (cx + gl, cy + gl, zt0), skip=("top", "bottom"))
    for nrm in ((0, 1, 0), (0, -1, 0), (1, 0, 0), (-1, 0, 0)):
        p = Vector((cx, cy, gz)) + Vector(nrm) * gl
        A.stamp("bars", p, nrm, (0, 0, 1), s, pids={glass["id"]}, depth=0.05)
    roof = iron_part(A, uv="prim", seed=3 + seed)
    q = math.sqrt(2) * s
    apex = zt1 + 0.42 * s
    A.lathe(roof, [(0.64 * q, zt1 - 0.01), (0.66 * q, zt1 + 0.07 * s), (0.16 * q, zt1 + 0.38 * s),
                   (0.1 * q, apex)], n=4, phase=math.pi / 4, center=(cx, cy), cap_bottom=True, cap_top=True)
    knob = A.part("brass", uv="prim", pattern="metal", edge_light=0.7, top_light=0.35, jitter=0.0)
    A.lathe(knob, [(0.1 * s, apex - 0.02), (0.15 * s, apex + 0.05 * s), (0.12 * s, apex + 0.12 * s),
                   (0.0, apex + 0.15 * s)], n=8, center=(cx, cy), cap_bottom=False)
    drop = A.part("brass", uv="prim", pattern="metal", edge_light=0.7, top_light=0.35, jitter=0.0, seed=4)
    A.lathe(drop, [(0.0, zb - 0.42 * s), (0.07 * s, zb - 0.38 * s), (0.12 * s, zb - 0.28 * s),
                   (0.07 * s, zb - 0.17 * s), (0.17 * s, zb - 0.07 * s), (0.22 * s, zb + 0.01)],
            n=8, center=(cx, cy), cap_top=False)
    return Vector((cx, cy, gz)), apex + 0.15 * s

# ----------------------------------------------------------------- wall lantern


def build_WallLantern():
    A = asset_for("WallLantern")
    cy = 0.95
    ring_z, ring_r = 2.28, 0.13
    # the lantern's knob top sits just inside the bottom of the ring that hangs it
    zb = ring_z - ring_r + 0.02 - (0.13 + 1.0 + 0.12 + 0.42 + 0.15)
    glass_c, top = lantern(A, 0.0, cy, zb, s=1.0)
    plate = iron_part(A, seed=7)
    A.cbox(plate, (-0.26, 0.0, 1.3), (0.26, 0.09, 2.6), c=0.03, skip=("front",))
    arm = iron_part(A, seed=8, streak=0.3)
    A.cbox(arm, (-0.055, 0.0, 2.25), (0.055, cy + 0.22, 2.37), c=0.02, skip=("front",))
    tip = A.part("brass", uv="prim", pattern="metal", edge_light=0.7, top_light=0.35, jitter=0.0, seed=9)
    A.lathe(tip, [(0.0, cy + 0.2), (0.07, cy + 0.22), (0.085, cy + 0.29), (0.05, cy + 0.36), (0.0, cy + 0.37)],
            n=8, matrix=T((0, 0, 2.31)) @ Z2Y @ T((0, 0, 0)), cap_bottom=False, cap_top=False)
    # the lantern hangs from the arm by a ring round it (ring plane XZ: it loops round the arm)
    hoop = iron_part(A, uv="prim", seed=10)
    loop_tube(A, hoop, [(ring_r * math.cos(a), cy, ring_z + ring_r * math.sin(a))
                        for a in (2 * math.pi * k / 8 for k in range(8))], (0, 1, 0), 0.03, n=4)
    # curved brace from the plate up under the arm
    brace = iron_part(A, uv="prim", seed=11)
    p0, p1, p2 = Vector((0, 0.06, 1.5)), Vector((0, 0.12, 2.2)), Vector((0, cy * 0.72, 2.26))
    pts = [(1 - t) ** 2 * p0 + 2 * (1 - t) * t * p1 + t * t * p2 for t in (i / 6 for i in range(7))]
    A.sweep(brace, pts, 0.045, n=6, cap0=False, cap1=False)
    for z in (1.39, 2.5):
        A.stamp("bolt", (0, 0.09, z), (0, 1, 0), (0, 0, 1), 0.06, pids={plate["id"]}, depth=0.04,
                color="#A4AEEA", rim="#1B1F44")
    A.extra["light_point"] = tuple(glass_c)
    return A

# ----------------------------------------------------------------- hanging lantern


def build_HangingLantern():
    A = asset_for("HangingLantern")
    s = 1.1
    rose = iron_part(A, uv="prim", seed=1)
    A.lathe(rose, [(0.1, -0.26), (0.22, -0.18), (0.34, -0.07), (0.34, 0.0)], n=8, cap_bottom=True,
            cap_top=False)
    # 4 chain links in alternating planes, link 0.42 x 0.24, wire r 0.042. Real chain:
    # the pitch is the link's INNER length, so each link's end wire sits inside the
    # next link's opening, touching it, never through it.
    Lk, Wk, r = 0.42, 0.24, 0.042
    pitch = Lk - 4 * r + 0.008
    zc = -0.18 - Lk / 2 + r                      # first link's top wire hidden in the rose
    for i in range(4):
        link = A.part("chain", uv="prim", pattern="metal", edge_light=0.8, top_light=0.35, jitter=0.0,
                      ao_floor=0.6, seed=20 + i)
        cl = stadium(Lk - 2 * r, Wk - 2 * r)
        if i % 2 == 0:
            pts = [(a, 0.0, zc + z) for a, z in cl]
            pn = (0, 1, 0)
        else:
            pts = [(0.0, a, zc + z) for a, z in cl]
            pn = (1, 0, 0)
        loop_tube(A, link, pts, pn, r, n=4)
        last_c, last_odd = zc, i % 2 == 1
        zc -= pitch
    # the lantern's hoop hangs in the last link, in the other plane
    hr, hw_r = 0.13, 0.035
    bottom_wire = last_c - (Lk / 2 - r)
    hc = bottom_wire + r + hw_r + 0.004 - hr
    hoop = iron_part(A, uv="prim", seed=30)
    if last_odd:                                 # last link in YZ -> hoop in XZ
        hp = [(hr * math.cos(a), 0.0, hc + hr * math.sin(a)) for a in (2 * math.pi * k / 8 for k in range(8))]
        hn = (0, 1, 0)
    else:
        hp = [(0.0, hr * math.cos(a), hc + hr * math.sin(a)) for a in (2 * math.pi * k / 8 for k in range(8))]
        hn = (1, 0, 0)
    loop_tube(A, hoop, hp, hn, hw_r, n=4)
    # lantern under it: the knob top sits just inside the hoop's bottom wire
    knob_top = hc - hr + 0.02
    zb = knob_top - (0.13 + 1.0 + 0.12 + 0.42 + 0.15) * s
    glass_c, _ = lantern(A, 0.0, 0.0, zb, s=s, seed=5)
    A.extra["light_point"] = tuple(glass_c)
    return A

# ----------------------------------------------------------------- ceiling beam


def build_CeilingBeam():
    A = asset_for("CeilingBeam")
    beam = A.part("frame", pattern="wood", grain_axis=(1, 0, 0), grain=0.55, jitter=0.0, edge_light=0.6,
                  top_light=0.2, seed=3, grain_scale=0.8)
    A.cbox(beam, (-4.0, -0.6, -1.2), (4.0, 0.6, 0.0), c=0.09, skip=("top",),
           edge_filter=lambda e: abs((e.verts[0].co - e.verts[1].co).normalized().x) > 0.99)
    ends = A.part("frame", pattern="wood", grain_axis=(1, 0, 0), grain=0.5, jitter=0.0, edge_light=0.3,
                  top_light=0.1, seed=3, uv_scale=0.35)
    A.claim(ends, [f for f in A.faces_of([beam["id"]]) if abs(f.normal.x) > 0.9])
    # straps 2 studs in from each end: clear of a BeamBracket's 1.5-deep seat, and an even
    # 4-stud strap rhythm when beams are laid end to end
    for cx in (-2.0, 2.0):
        strap = iron_part(A, seed=int(cx * 10), streak=0.0)
        hw = 0.16
        poly = [(cx - hw, y, z) for (y, z) in (
            (-0.645, 0.0), (-0.645, -1.13), (-0.53, -1.245), (0.53, -1.245), (0.645, -1.13), (0.645, 0.0),
            (0.6, 0.0), (0.6, -1.11), (0.51, -1.2), (-0.51, -1.2), (-0.6, -1.11), (-0.6, 0.0))]
        A.prism(strap, poly, (2 * hw, 0, 0))
        # drop the faces glued to the beam and the two ends hidden in the ceiling
        A.drop(lambda f: f[A.L_pid] == strap["id"] + 1 and (
            abs(f.calc_center_median().z) < 1e-4 or
            (abs(abs(f.calc_center_median().y) - 0.6) < 1e-3 and f.normal.y * f.calc_center_median().y < 0) or
            (abs(f.calc_center_median().z + 1.2) < 1e-3 and f.normal.z > 0.5) or
            (abs(f.normal.x) < 0.9 and abs(f.normal.y) > 0.3 and abs(f.normal.z) > 0.3 and
             f.normal.dot(Vector((0, f.calc_center_median().y, f.calc_center_median().z + 0.6))) < 0)))
        for y, z, nrm, up in (((-0.645, -0.35, (0, -1, 0), (0, 0, 1))), ((0.645, -0.35, (0, 1, 0), (0, 0, 1))),
                              ((-0.645, -0.85, (0, -1, 0), (0, 0, 1))), ((0.645, -0.85, (0, 1, 0), (0, 0, 1))),
                              ((0.0, -1.245, (0, 0, -1), (0, 1, 0)))):
            A.stamp("bolt", (cx, y, z), nrm, up, 0.065, pids={strap["id"]}, depth=0.04, color="#A4AEEA",
                    rim="#1B1F44")

    def paint_fn(asset, ctx):
        # darker joint line at both ends so tiled beams read as separate timbers
        P, col, pid = ctx["P"], ctx["col"], ctx["pid"]
        m = np.isin(pid, [beam["id"]])
        dx = 4.0 - np.abs(P[:, 0])
        k = (1 - Q.smooth(0.0, 0.18, dx)) * m
        col[:] = Q._mix(col, col * 0.55, k)
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- beam bracket


def build_BeamBracket():
    A = asset_for("BeamBracket")
    plate = iron_part(A, seed=1)
    A.cbox(plate, (-0.32, 0.0, 0.0), (0.32, 0.12, 1.38), c=0.03, skip=("front", "top"))
    seat = iron_part(A, seed=2)
    A.cbox(seat, (-0.7, 0.0, 1.38), (0.7, 1.5, 1.5), c=0.03, skip=("front",))
    tabs = iron_part(A, seed=3)
    for sx in (-1, 1):                            # inner faces at +-0.61: a 1.2 beam drops in
        x0, x1 = sorted((sx * 0.61, sx * 0.69))
        A.cbox(tabs, (x0, 0.15, 1.5), (x1, 1.5, 1.72), c=0.02, skip=("bottom",))
    strut = iron_part(A, seed=4, streak=0.3)
    # plate foot (y 0.12, z 0.15..0.5) up to the seat's underside (z 1.38, y 0.7..1.1)
    poly = [(-0.14, 0.12, 0.15), (-0.14, 0.12, 0.5), (-0.14, 0.7, 1.38), (-0.14, 1.1, 1.38)]
    A.prism(strut, poly, (0.28, 0, 0))
    A.drop(lambda f: f[A.L_pid] == strut["id"] + 1 and (
        (f.normal.y < -0.9 and abs(f.calc_center_median().y - 0.12) < 1e-3) or
        (f.normal.z > 0.9 and abs(f.calc_center_median().z - 1.38) < 1e-3)))
    for z in (0.3, 1.15):
        for sx in (-1, 1):
            A.stamp("bolt", (sx * 0.21, 0.12, z), (0, 1, 0), (0, 0, 1), 0.07, pids={plate["id"]}, depth=0.04,
                    color="#A4AEEA", rim="#1B1F44")
    for y in (0.45, 1.2):
        for sx in (-1, 1):
            A.stamp("bolt", (sx * 0.69, y, 1.61), (sx, 0, 0), (0, 0, 1), 0.05, pids={tabs["id"]}, depth=0.04,
                    color="#A4AEEA", rim="#1B1F44")
    A.extra["beam_seat_design"] = (0.0, 0.75, 1.5)
    return A

# ----------------------------------------------------------------- banner


def build_Banner_Wall():
    A = asset_for("Banner_Wall")
    W, ztop, zside, ztip = 1.3, 6.55, 1.4, 0.4
    NC, NR = 8, 10

    def zbot(x):
        return ztip + (zside - ztip) * abs(x) / W

    def yf(x, z):
        f = 1 - (z - ztip) / (ztop - ztip)                     # 0 at the top, 1 at the tip
        return 0.3 + 0.15 * math.sin(2 * math.pi * (x + 0.15) / 1.3) * (0.3 + 0.7 * f) + 0.05 * f

    th = 0.05
    cloth = A.part("cloth", uv="prim", pattern="cloth", edge_light=0.35, top_light=0.12, jitter=0.0,
                   ao_floor=0.6, seed=1)
    bm = A.bm
    F, B = [], []
    for i in range(NC + 1):
        x = -W + 2 * W * i / NC
        cf, cb = [], []
        for j in range(NR + 1):
            t = j / NR
            z = ztop + (zbot(x) - ztop) * t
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
    ctr = Vector((0, 0.3, 3.5))
    # side and bottom edge strips (the top edge hides in the sleeve)
    for i in (0, NC):
        for j in range(NR):
            q = [F[i][j], F[i][j + 1], B[i][j + 1], B[i][j]]
            gam._face(bm, q, (1 if i else -1, 0, 0),
                      [(9.0 + (i > 0) * 0.5 + (v in (B[i][j], B[i][j + 1])) * th, v.co.z) for v in q])
    for i in range(NC):
        q = [F[i][NR], F[i + 1][NR], B[i + 1][NR], B[i][NR]]
        mid = (F[i][NR].co + F[i + 1][NR].co) / 2
        out = Vector((mid.x, 0, mid.z - 3.0)).normalized() if abs(mid.x) > 1e-6 else Vector((0, 0, -1))
        gam._face(bm, q, ("from", (0, 0.27, 2.0)),
                  [(10.5 + v.co.x * 1.2, (v in (B[i][NR], B[i + 1][NR])) * th) for v in q])
    A.claim(cloth)
    sleeve = A.part("cloth", uv="prim", pattern="cloth", edge_light=0.4, top_light=0.2, jitter=0.0, seed=2,
                    fold_light=0.0, fold_dark=0.0)
    A.lathe(sleeve, [(0.15, -1.32), (0.15, 1.32)], n=10, matrix=T((0, 0.3, 6.6)) @ Z2X)
    rod = A.part("frame", uv="prim", pattern="wood", grain_axis=(1, 0, 0), grain=0.5, jitter=0.0,
                 edge_light=0.5, top_light=0.25, seed=5)
    A.lathe(rod, [(0.09, -1.5), (0.09, 1.5)], n=8, cap_bottom=False, cap_top=False,
            matrix=T((0, 0.3, 6.6)) @ Z2X)
    for sx in (-1, 1):
        fin = A.part("brass", uv="prim", pattern="metal", edge_light=0.75, top_light=0.4, jitter=0.0, seed=6)
        A.lathe(fin, [(0.0, -0.15), (0.1, -0.13), (0.15, -0.04), (0.14, 0.06), (0.09, 0.13), (0.0, 0.16)],
                n=8, matrix=T((sx * 1.56, 0.3, 6.6)) @ Ry(90 * sx))
        hook = iron_part(A, seed=7)
        x0, x1 = sorted((sx * 1.35, sx * 1.41))
        A.cbox(hook, (x0, 0.0, 6.43), (x1, 0.42, 6.51), c=0.015, skip=("front", "back"))
        A.cbox(hook, (x0, 0.42, 6.43), (x1, 0.48, 6.7), c=0.015)
    tass = A.part("turqcloth", uv="prim", pattern="cloth", edge_light=0.4, top_light=0.25, jitter=0.0,
                  fold_light=0.0, fold_dark=0.0)
    ty = yf(0.0, ztip) - th / 2
    A.lathe(tass, [(0.0, 0.0), (0.14, 0.03), (0.11, 0.2), (0.06, 0.27), (0.1, 0.33), (0.06, 0.42), (0.0, 0.46)],
            n=8, center=(0.0, ty))
    A.stamp("anchor", (0.0, 0.33, 3.6), (0, 1, 0), (0, 0, 1), 1.65, pids={cloth["id"]}, depth=0.3,
            color="#2ED6C8", rim="#F3EAD0", rim_w=0.03, alpha=0.97, gclass=0)

    def paint_fn(asset, ctx):
        P, FN, pid, col = ctx["P"], ctx["FN"], ctx["pid"], ctx["col"]
        m = (pid == cloth["id"]) & (FN[:, 1] > 0.3)
        x, z = np.abs(P[:, 0]), P[:, 2]
        d_side = W - x
        # distance above the V edge (from (0, ztip) to (W, zside))
        nx, nz = -(zside - ztip), W
        ln = math.hypot(nx, nz)
        d_v = ((x - 0.0) * nx + (z - ztip) * nz) / ln
        d_top = 6.42 - z
        d = np.minimum(np.minimum(d_side, d_v), d_top)
        band = Q.smooth(0.1, 0.125, d) * (1 - Q.smooth(0.23, 0.255, d))
        thin = Q.smooth(0.3, 0.315, d) * (1 - Q.smooth(0.335, 0.35, d))
        k = band * m
        col[:] = Q._mix(col, np.tile(Q.lin("#2ED6C8"), (len(col), 1)) * (0.85 + 0.15 * ctx["AO"][:, None]), k)
        col[:] = Q._mix(col, np.tile(Q.lin("#F3EAD0"), (len(col), 1)) * 0.9, thin * m * 0.85)
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- fishing net


def build_FishingNet_Wall():
    A = asset_for("FishingNet_Wall")
    PX, PZ = 2.75, 3.72
    for sx in (-1, 1):
        peg = A.part("frame", uv="prim", pattern="wood", grain_axis=(0, 1, 0), grain=0.4, jitter=0.0,
                     edge_light=0.55, top_light=0.25, seed=2)
        A.lathe(peg, [(0.1, 0.0), (0.1, 0.42), (0.15, 0.46), (0.15, 0.55), (0.0, 0.59)], n=8, cap_bottom=False,
                matrix=T((sx * PX, 0, PZ)) @ Z2Y)

    def rope_z(x):
        s = (x + PX) / (2 * PX)
        return PZ - 0.42 * math.sin(math.pi * s)

    def rope_y(x):
        s = (x + PX) / (2 * PX)
        return 0.3 - 0.07 * math.sin(math.pi * s)

    rp = [(x, rope_y(x), rope_z(x)) for x in np.linspace(-PX, PX, 13)]
    top = A.part("rope", uv="prim", pattern="rope", edge_light=0.2, top_light=0.3, jitter=0.0, ao_floor=0.55,
                 twist=2.6, height_grad=False)
    A.sweep(top, rp, 0.065, n=5, cap0=False, cap1=False)

    Ns, Nt = 8, 5
    X0 = PX - 0.15

    def net_pt(u, v, fam):
        s, t = u / Ns, v / Nt
        x = (s - 0.5) * 2 * X0 * (1 - 0.16 * t)
        zt = rope_z(x) - 0.03
        zb = 0.95 - 0.8 * math.sin(math.pi * s)
        z = zt + (zb - zt) * t - 0.16 * math.sin(math.pi * s) * math.sin(math.pi * t)   # rows sag
        y = rope_y(x) - 0.04 + 0.22 * math.sin(math.pi * s) * t + 0.04 * math.sin(7 * s + 4 * t)
        return Vector((x, y + (0.05 if fam else 0.0), z))

    hw = 0.045
    bm = A.bm
    strands = A.part("twine", uv="prim", pattern="rope", edge_light=0.1, top_light=0.25, jitter=0.0,
                     ao_floor=0.6, twist=3.0, groove=0.45, height_grad=False, ribbon=True, ribbon_w=2 * hw,
                     circ=2 * hw)

    def ribbon(pts, hw=hw):
        """One flat strip facing +Y per strand, mitred at its bends: shared verts, so a
        strand is ONE UV island (u across 0..2hw, v = length along)."""
        n = len(pts)
        L = [0.0]
        for a, b in zip(pts[:-1], pts[1:]):
            L.append(L[-1] + (b - a).length)
        left, right = [], []
        for i in range(n):
            t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
            w = t.cross(Vector((0, 1, 0)))
            w = w.normalized() * hw if w.length > 1e-6 else Vector((hw, 0, 0))
            left.append(bm.verts.new(pts[i] - w))
            right.append(bm.verts.new(pts[i] + w))
        for i in range(n - 1):
            gam._face(bm, [left[i], right[i], right[i + 1], left[i + 1]], (0, 1, 0),
                      [(0, L[i]), (2 * hw, L[i]), (2 * hw, L[i + 1]), (0, L[i + 1])])

    def clip_line(k, fam):
        # points of strand u - v = k (fam 0) or u + v = k (fam 1), sampled every 0.5 in v
        pts = []
        vs = np.arange(-Nt - Ns, 2 * (Nt + Ns), 0.5)
        for v in vs:
            u = v + k if fam == 0 else k - v
            if -1e-9 <= u <= Ns + 1e-9 and -1e-9 <= v <= Nt + 1e-9:
                pts.append((u, v))
        return pts

    for fam in (0, 1):
        ks = range(-Nt, Ns + 1) if fam == 0 else range(0, Ns + Nt + 1)
        for k in ks:
            uv = clip_line(k, fam)
            if len(uv) < 2:
                continue
            ribbon([net_pt(u, v, fam) for u, v in uv])
    # edge cords down both sides and along the bottom: the strands end ON a cord, not in stubs
    mid = 0.025
    for u in (0, Ns):
        ribbon([net_pt(u, v, 0) + Vector((0, mid, 0)) for v in np.arange(0, Nt + 0.01, 0.5)], hw=0.06)
    ribbon([net_pt(u, Nt, 0) + Vector((0, mid, 0)) for u in np.arange(0, Ns + 0.01, 0.5)], hw=0.06)
    A.claim(strands)
    # four cork floats threaded on the top rope
    for s in (0.18, 0.39, 0.61, 0.82):
        x = -PX + 2 * PX * s
        p = Vector((x, rope_y(x), rope_z(x)))
        d = Vector((x + 0.05, rope_y(x + 0.05), rope_z(x + 0.05))) - Vector((x - 0.05, rope_y(x - 0.05),
                                                                                 rope_z(x - 0.05)))
        R = d.normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
        cork = A.part("netfloat", uv="prim", pattern="cork", edge_light=0.45, top_light=0.25, jitter=0.12,
                      seed=int(s * 100), ao_floor=0.6, smooth_angle=70.0)
        A.lathe(cork, [(0.13, -0.26), (0.21, -0.17), (0.23, 0.0), (0.21, 0.17), (0.13, 0.26)], n=7,
                matrix=T(p) @ R)
    # a turquoise glass float tied at the bottom right
    gp = net_pt(Ns * 0.8, Nt * 0.95, 1)
    ball = A.part("glassball", uv="prim", pattern="metal", edge_light=0.6, top_light=0.5, jitter=0.0,
                  ao_floor=0.75, height_grad=False)
    gc = gp + Vector((0.0, 0.08, -0.2))
    A.lathe(ball, [(0.0, -0.22), (0.15, -0.16), (0.22, 0.0), (0.15, 0.16), (0.0, 0.22)], n=8,
            center=(gc.x, gc.y), matrix=T((0, 0, gc.z)))
    A.stamp("glint", gc + Vector((-0.07, 0.2, 0.08)), (0, 1, 0), (0, 0, 1), 0.09, pids={ball["id"]}, depth=0.2,
            facing=0.3)
    A.extra["pegs_design"] = [(-PX, 0.0, PZ), (PX, 0.0, PZ)]
    return A

# ----------------------------------------------------------------- ship wheel


def build_ShipWheel_Wall():
    A = asset_for("ShipWheel_Wall")
    mount = iron_part(A, seed=1)
    A.cbox(mount, (-0.24, 0.0, -0.24), (0.24, 0.08, 0.24), c=0.03, skip=("front",))
    axle = iron_part(A, uv="prim", seed=2)
    A.lathe(axle, [(0.13, 0.08), (0.13, 0.27)], n=8, cap_bottom=False, cap_top=False, matrix=Z2Y)
    hub = A.part("frame", uv="prim", pattern="wood", grain=0.4, jitter=0.0, edge_light=0.6, top_light=0.25,
                 seed=3)
    A.lathe(hub, [(0.3, 0.25), (0.37, 0.3), (0.37, 0.56), (0.31, 0.62)], n=12, cap_bottom=True, cap_top=False,
            matrix=Z2Y)
    cap = A.part("brass", uv="prim", pattern="metal", edge_light=0.8, top_light=0.4, jitter=0.0, streak=0.4)
    A.lathe(cap, [(0.31, 0.615), (0.25, 0.68), (0.13, 0.72), (0.0, 0.735)], n=12, cap_bottom=False, matrix=Z2Y)
    rim = A.part("frame", uv="prim", pattern="wood", grain=0.5, jitter=0.0, edge_light=0.65, top_light=0.25,
                 seed=4)
    A.lathe(rim, [(1.0, 0.3), (1.22, 0.3), (1.22, 0.5), (1.18, 0.55), (1.04, 0.55), (1.0, 0.5), (1.0, 0.3)],
            n=18, cap_bottom=False, cap_top=False, matrix=Z2Y)
    for k in range(8):
        a = k * 45.0
        M = T((0, 0.43, 0)) @ Ry(90 - a)
        sp = A.part("frame", uv="prim", pattern="wood", grain=0.45, jitter=0.06, edge_light=0.55, top_light=0.25,
                    seed=10 + k, grain_axis=(math.cos(math.radians(a)), 0, math.sin(math.radians(a))))
        A.lathe(sp, [(0.075, 0.3), (0.075, 1.08)], n=6, cap_bottom=False, cap_top=False, matrix=M)
        hd = A.part("plank", uv="prim", pattern="wood", grain=0.35, jitter=0.05, edge_light=0.6, top_light=0.3,
                    seed=20 + k, grain_axis=(math.cos(math.radians(a)), 0, math.sin(math.radians(a))))
        A.lathe(hd, [(0.075, 1.15), (0.075, 1.26), (0.1, 1.32), (0.072, 1.42), (0.105, 1.51), (0.065, 1.6),
                     (0.0, 1.63)], n=6, cap_bottom=False, matrix=M)
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        A.stamp("bolt", (1.11 * ca, 0.55, 1.11 * sa), (0, 1, 0), (0, 0, 1), 0.055, pids={rim["id"]}, depth=0.05,
                color="#F2C55C", rim="#8A5A14", glint=0.5, gclass=2)

    def paint_fn(asset, ctx):
        P, FN, pid, col, cls = ctx["P"], ctx["FN"], ctx["pid"], ctx["col"], ctx["cls"]
        r = np.hypot(P[:, 0], P[:, 2])
        m = (pid == rim["id"]) & (FN[:, 1] > 0.8)
        k = Q.smooth(1.065, 1.075, r) * (1 - Q.smooth(1.145, 1.155, r)) * m
        brass = np.tile(Q.lin("#E3A940"), (len(col), 1)) * (0.85 + 0.25 * Q.fbm(P * 3.0, 2)[:, None])
        col[:] = Q._mix(col, brass, k)
        cls[k > 0.5] = 2
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- crossed oars


def oar(A, M, seed):
    d = (M.to_3x3() @ Vector((0, 0, 1))).normalized()
    o = M @ Vector((0, 0, 0))
    wood = dict(pattern="wood", grain_axis=tuple(d), grain=0.45, jitter=0.0, edge_light=0.55, top_light=0.25)
    grip = A.part("plank", uv="prim", seed=seed, **dict(wood, grain=0.3))
    A.lathe(grip, [(0.0, 0.0), (0.07, 0.015), (0.098, 0.07), (0.098, 0.5), (0.085, 0.56)], n=6,
            cap_top=False, matrix=M)
    shaft = A.part("frame", uv="prim", seed=seed + 1, **wood)
    A.lathe(shaft, [(0.085, 0.55), (0.115, 0.62), (0.115, 3.3), (0.09, 3.6)], n=6, cap_bottom=False, cap_top=False,
            matrix=M)
    collar = A.part("rope", uv="prim", pattern="rope", edge_light=0.25, top_light=0.3, jitter=0.0,
                    ao_floor=0.55, twist=2.2, height_grad=False)
    A.lathe(collar, [(0.115, 1.45), (0.14, 1.49), (0.14, 1.76), (0.115, 1.8)], n=6, cap_bottom=False,
            cap_top=False, matrix=M)
    blade = A.part("frame", seed=seed + 2, **dict(wood, grain=0.4), oar_o=tuple(o), oar_d=tuple(d))
    outline = [(-0.08, 3.45), (0.08, 3.45), (0.22, 3.9), (0.3, 4.4), (0.31, 5.0), (0.25, 5.3), (0.0, 5.42),
               (-0.25, 5.3), (-0.31, 5.0), (-0.3, 4.4), (-0.22, 3.9)]
    A.prism(blade, [(x, -0.05, z) for x, z in outline], (0, 0.1, 0), c=0.03, front_only=False)
    A.transform([blade["id"]], M)
    return blade


def build_OarsCrossed():
    A = asset_for("OarsCrossed")
    bA = oar(A, T((-1.92, 0.16, 0.08)) @ Ry(45), 1)
    bB = oar(A, T((1.92, 0.4, 0.08)) @ Ry(-45), 11)
    # the shafts cross at x 0, z 2.0 (0.08 + 1.92): the peg pins them there
    peg = A.part("frame", uv="prim", pattern="wood", grain_axis=(0, 1, 0), grain=0.4, jitter=0.0,
                 edge_light=0.55, top_light=0.25, seed=30)
    A.lathe(peg, [(0.12, 0.0), (0.12, 0.54)], n=8, cap_bottom=False, cap_top=False, matrix=T((0, 0, 2.0)) @ Z2Y)
    knob = A.part("brass", uv="prim", pattern="metal", edge_light=0.75, top_light=0.4, jitter=0.0)
    A.lathe(knob, [(0.12, 0.53), (0.17, 0.57), (0.17, 0.64), (0.1, 0.68), (0.0, 0.69)], n=8, cap_bottom=False,
            matrix=T((0, 0, 2.0)) @ Z2Y)

    def paint_fn(asset, ctx):
        P, pid, col, cls = ctx["P"], ctx["pid"], ctx["col"], ctx["cls"]
        for b in (bA, bB):
            m = pid == b["id"]
            if not m.any():
                continue
            o, d = np.array(b["oar_o"]), np.array(b["oar_d"])
            t = (P[m] - o) @ d
            tip = Q.smooth(4.83, 4.86, t)
            line = Q.smooth(4.66, 4.68, t) * (1 - Q.smooth(4.75, 4.77, t))
            c = col[m]
            c = Q._mix(c, np.tile(Q.lin("#2ED6C8"), (len(c), 1)) * (0.8 + 0.2 * ctx["AO"][m][:, None]), tip)
            c = Q._mix(c, np.tile(Q.lin("#F3EAD0"), (len(c), 1)) * 0.92, line)
            col[m] = c
            sub = cls[m]
            sub[(tip + line) > 0.5] = 0
            cls[m] = sub
    A.extra["paint_fn"] = paint_fn
    return A

# ----------------------------------------------------------------- barnacles


# Barnacle kinds: sides, height / base radius, profile (r, z) as fractions of (r, h).
# Low wide volcanoes (about 2x wider than tall): a flared foot, steeper upper wall, a flat
# top with a clear rim and a shallow recessed lid. Few sides = a few big plates, kept sharp.
BARNACLE_KIND = {
    "L": (6, 0.85, [(1.0, None), (0.68, 0.38), (0.47, 1.0), (0.33, 0.9)]),   # 40 tris
    "M": (5, 0.85, [(1.0, None), (0.68, 0.38), (0.47, 1.0), (0.33, 0.9)]),   # 33 tris
    "S": (5, 0.8, [(1.0, None), (0.52, 1.0), (0.36, 0.9)]),                  # 23 tris
    "T": (5, 0.65, [(1.0, None), (0.45, 1.0)]),                               # 13 tris
}


def barnacle(A, x, z, r, kind="M", tilt=(0.0, 0.0), seed=0):
    """A low, wide barnacle volcano: plate facets on the side, a flat top with a rim, a small
    slit lid painted on top (teal-grey, never black, never round), algae at the foot."""
    n, hr, prof = BARNACLE_KIND[kind]
    h = hr * r
    phi = (seed * 137.5) % 360.0                     # each barnacle's plates and slit turned its own way
    M = T((x, 0.0, z)) @ Rx(tilt[0]) @ Rz(tilt[1]) @ Z2Y @ Rz(phi)
    M3 = M.to_3x3()
    ax = tuple((M3 @ Vector((0, 0, 1))).normalized())
    ref = tuple((M3 @ Vector((1, 0, 0))).normalized())
    base = -(r * math.sin(math.radians(max(abs(tilt[0]), abs(tilt[1])))) + 0.03)
    pts = [(f * r, base if fz is None else fz * h) for f, fz in prof]
    # smooth_angle 70: the plate facets and the profile bends shade soft (hard facets read as
    # rock nuggets or crystals close up); the rim (about 90-100 deg) stays hard, so the flat
    # top and the volcano outline remain; the plates are carried by the painted seams and ribs
    part = A.part("barnacle", uv="prim", pattern="barnacle", plates=n, H=h, R=r, center=(x, 0.0, z), axis=ax,
                  ref=ref, edge_light=0.12, top_light=0.15, jitter=0.1, seed=seed, height_grad=False, ao_floor=0.55,
                  smooth_angle=70.0)
    fs = A.lathe(part, pts, n=n, phase=0.0, cap_bottom=False, cap_top=True, matrix=None)
    # break the regular polygon (a regular one reads as a hex nut): each plate its own
    # width, and the rim toothed (each plate's tip at its own height); the lid ring stays flat
    # the foot spreads unevenly on the stone (wider jitter than the plates above it)
    rng = __import__("random").Random(seed * 7919 + n)
    wid = [1.0 + rng.uniform(-0.1, 0.1) for _ in range(n)]
    foot = [1.0 + rng.uniform(-0.08, 0.2) for _ in range(n)]
    tooth = [rng.uniform(-0.09, 0.09) for _ in range(n)]
    rim_z = max(fz for _, fz in prof if fz is not None) * h
    vs = list({v for f in fs for v in f.verts})
    for v in vs:
        k = int(round(math.atan2(v.co.y, v.co.x) / (2 * math.pi / n))) % n
        s = foot[k] if v.co.z < 0.0 else wid[k]
        v.co.x *= s
        v.co.y *= s
        if abs(v.co.z - rim_z) < 1e-6 and len(prof) > 2:
            v.co.z += tooth[k] * h
    bmesh.ops.transform(A.bm, matrix=M, verts=vs)


def flatten_to_wall(A):
    for v in A.bm.verts:
        if v.co.y < 0.0:
            v.co.y = 0.0


def barnacle_set(name, items, scale, tilt_max=12.0):
    """items: (kind, x, z, r). Each barnacle leans out from the clump centre a little.
    The layouts are packed so every small one sits on a bigger one's foot (centre distance
    0.78-0.86 x the radii: the inscribed plates touch or overlap), one crusty patch; `scale`
    brings each clump back to the size of the previous set."""
    A = asset_for(name)
    items = [(k, x * scale, z * scale, r * scale) for k, x, z, r in items]
    cx = sum(i[1] for i in items) / len(items)
    cz = sum(i[2] for i in items) / len(items)
    far = max(math.hypot(i[1] - cx, i[2] - cz) for i in items)
    for s, (kind, x, z, r) in enumerate(items):
        dx, dz = (x - cx) / far, (z - cz) / far
        wob = ((s * 53) % 9 - 4) * 1.0                   # a few degrees of disorder
        barnacle(A, x, z, r, kind, (tilt_max * dz + wob, -tilt_max * dx - wob * 0.6), seed=s + 1)
    flatten_to_wall(A)
    return A


def build_BarnacleCluster_A():
    return barnacle_set("BarnacleCluster_A", [
        ("L", -0.12, 0.05, 0.30), ("L", 0.30, -0.12, 0.24), ("M", 0.282, 0.224, 0.16), ("M", -0.38, -0.23, 0.17),
        ("M", 0.04, -0.332, 0.15), ("S", -0.447, 0.127, 0.10), ("S", 0.486, 0.085, 0.09), ("S", -0.195, 0.378, 0.10),
        ("T", 0.151, 0.322, 0.05), ("T", 0.467, -0.278, 0.055), ("T", -0.484, -0.366, 0.05)], scale=1.08)


def build_BarnacleCluster_B():
    return barnacle_set("BarnacleCluster_B", [
        ("T", -0.787, -0.326, 0.05), ("S", -0.693, -0.271, 0.09), ("M", -0.513, -0.179, 0.15),
        ("L", -0.18, -0.04, 0.27), ("L", 0.237, 0.096, 0.24), ("M", 0.551, 0.236, 0.16), ("S", 0.736, 0.336, 0.09),
        ("T", 0.831, 0.39, 0.05), ("M", 0.054, -0.304, 0.14), ("S", -0.233, 0.258, 0.09),
        ("T", 0.366, -0.09, 0.05)], scale=1.13)


def build_BarnacleCluster_C():
    return barnacle_set("BarnacleCluster_C", [
        ("L", -0.30, 0.10, 0.36), ("L", 0.263, -0.088, 0.33), ("M", -0.01, 0.441, 0.16), ("M", 0.016, -0.429, 0.16),
        ("S", 0.514, 0.172, 0.10), ("S", -0.626, -0.123, 0.11), ("S", 0.489, -0.359, 0.09), ("S", -0.505, 0.417, 0.09),
        ("S", 0.187, 0.398, 0.08), ("T", -0.619, 0.116, 0.05), ("S", 0.612, -0.034, 0.09)], scale=1.12)

# ----------------------------------------------------------------- seaweed


def build_SeaweedTuft():
    A = asset_for("SeaweedTuft")
    hold = A.part("kelpbase", uv="prim", pattern="stone", edge_light=0.4, top_light=0.25, jitter=0.0, ao_floor=0.5,
                  smooth_angle=75.0)
    A.lathe(hold, [(0.19, -0.02), (0.16, 0.08), (0.09, 0.15), (0.0, 0.17)], n=8, cap_bottom=False,
            matrix=T((0, 0, 2.0)) @ Z2Y)
    bm = A.bm
    blades = [(-0.06, -0.42, 1.6, 0.13), (-0.03, -0.15, 1.95, 0.15), (0.0, 0.08, 1.75, 0.16),
              (0.03, 0.3, 1.9, 0.14), (0.06, 0.48, 1.45, 0.12)]
    for k, (x0, dx, L, wmax) in enumerate(blades):
        part = A.part("seaweed", uv="prim", pattern="seaweed", length=L, edge_light=0.45, top_light=0.25,
                      jitter=0.08, seed=k, height_grad=False, ao_floor=0.6)
        NS = 5
        P = []
        for i in range(NS + 1):
            t = i / NS
            P.append(Vector((x0 + dx * t ** 1.3 + 0.15 * t * math.sin(2.2 * t * math.pi + 1.7 * k),
                             0.1 + 0.3 * t ** 1.6 + 0.04 * math.sin(3 * t + k),
                             1.98 - L * t)))
        dist = [0.0]
        for a, b in zip(P[:-1], P[1:]):
            dist.append(dist[-1] + (b - a).length)
        secs = []
        for i in range(NS):
            t = i / NS
            tg = (P[min(i + 1, NS)] - P[max(i - 1, 0)]).normalized()
            S = tg.cross(Vector((0, 1, 0)))
            S = S.normalized() if S.length > 1e-6 else Vector((1, 0, 0))
            Fn = S.cross(tg).normalized()
            if Fn.y < 0:
                Fn = -Fn
            w = wmax * max(0.35, math.sin(math.pi * (0.12 + 0.88 * t)) ** 0.7)
            th = 0.012 + 0.22 * w
            secs.append((P[i], S, Fn, w, th))
        vs = []
        for (p, S, Fn, w, th) in secs:
            vs.append([bm.verts.new(p - S * w), bm.verts.new(p + Fn * th), bm.verts.new(p + S * w),
                       bm.verts.new(p - Fn * th)])
        apex = bm.verts.new(P[NS])
        wm = wmax
        for i in range(NS - 1):
            a, b = vs[i], vs[i + 1]
            wa, wb = secs[i][3], secs[i + 1][3]
            va, vb = dist[i], dist[i + 1]
            S, Fn = secs[i][1], secs[i][2]
            mid = (secs[i][0] + secs[i + 1][0]) / 2
            gam._face(bm, [a[0], a[1], b[1], b[0]], ("from", mid), [(0, va), (wa, va), (wb, vb), (0, vb)])
            gam._face(bm, [a[1], a[2], b[2], b[1]], ("from", mid), [(wa, va), (2 * wa, va), (2 * wb, vb), (wb, vb)])
            o = 2 * wm + 0.15
            gam._face(bm, [a[2], a[3], b[3], b[2]], ("from", mid),
                      [(o, va), (o + wa, va), (o + wb, vb), (o, vb)])
            gam._face(bm, [a[3], a[0], b[0], b[3]], ("from", mid),
                      [(o + wa, va), (o + 2 * wa, va), (o + 2 * wb, vb), (o + wb, vb)])
        a = vs[NS - 1]
        wa, va, vt = secs[NS - 1][3], dist[NS - 1], dist[NS]
        mid = (secs[NS - 1][0] + P[NS]) / 2
        o = 2 * wm + 0.15
        gam._face(bm, [a[0], a[1], apex], ("from", mid), [(0, va), (wa, va), (wa * 0.5, vt)])
        gam._face(bm, [a[1], a[2], apex], ("from", mid), [(wa, va), (2 * wa, va), (wa * 1.5, vt)])
        gam._face(bm, [a[2], a[3], apex], ("from", mid), [(o, va), (o + wa, va), (o + wa * 0.5, vt)])
        gam._face(bm, [a[3], a[0], apex], ("from", mid), [(o + wa, va), (o + 2 * wa, va), (o + wa * 1.5, vt)])
        A.claim(part)
    flatten_to_wall(A)
    return A

# ----------------------------------------------------------------- coral clump


def tapered(A, part, pts, r0, r1, tip):
    """Branch with a BLUNT end: the closing cone is half the end radius long, so with
    the part's smooth shading it reads as a rounded tip, not a pencil point."""
    n = len(pts)
    radii = [r0 + (r1 - r0) * i / (n - 1) for i in range(n)]
    return A.tube(part, pts, radii, n=6, tip=0.5 * r1)


def build_CoralClump():
    A = asset_for("CoralClump")
    rock = A.part("rock", pattern="stone", edge_light=0.5, top_light=0.3, jitter=0.0, ao_floor=0.5,
                  smooth_angle=70.0)
    A.lathe(rock, [(0.95, 0.0), (1.0, 0.14), (0.86, 0.4), (0.56, 0.62), (0.24, 0.72), (0.0, 0.75)], n=10,
            cap_bottom=False, matrix=Matrix.Diagonal((1.25, 0.85, 1.0, 1.0)))
    vs = list({v for f in A.faces_of([rock["id"]]) for v in f.verts})
    co = np.array([v.co[:] for v in vs])
    nz = Q.vnoise(co * 1.7 + 3.0) - 0.5
    for v, d in zip(vs, nz):
        rad = Vector((v.co.x, v.co.y, 0.0))
        if rad.length > 1e-4 and v.co.z > 0.01:
            v.co += rad.normalized() * d * 0.22
            v.co.z += d * 0.14
    cor = dict(pattern="coral", edge_light=0.35, top_light=0.3, jitter=0.06, ao_floor=0.55, height_grad=False,
               smooth_angle=78.0)
    # main branching coral
    for i, (pts, r0, r1, tip) in enumerate([
            ([(-0.35, 0.05, 0.4), (-0.38, 0.04, 0.8), (-0.33, 0.06, 1.15), (-0.36, 0.03, 1.45)], 0.17, 0.11, 0.1),
            ([(-0.37, 0.04, 0.85), (-0.6, 0.0, 1.1), (-0.78, -0.02, 1.45), (-0.85, 0.0, 1.75)], 0.11, 0.07, 0.07),
            ([(-0.34, 0.05, 1.1), (-0.12, 0.08, 1.35), (0.0, 0.1, 1.7), (0.05, 0.12, 2.0)], 0.1, 0.065, 0.065),
            ([(-0.36, 0.04, 1.4), (-0.45, 0.0, 1.7), (-0.42, -0.02, 2.05)], 0.09, 0.06, 0.06),
            ([(-0.6, 0.0, 1.1), (-0.48, -0.12, 1.35), (-0.4, -0.2, 1.55)], 0.07, 0.05, 0.05)]):
        p = A.part("coral", uv="prim", seed=i, **cor)
        tapered(A, p, pts, r0, r1, tip)
    for i, (pts, r0, r1, tip) in enumerate([
            ([(0.62, -0.12, 0.3), (0.67, -0.11, 0.65), (0.63, -0.12, 0.95)], 0.13, 0.09, 0.08),
            ([(0.66, -0.11, 0.6), (0.89, -0.07, 0.85), (0.99, -0.05, 1.15)], 0.08, 0.06, 0.06),
            ([(0.64, -0.12, 0.85), (0.47, -0.17, 1.08), (0.42, -0.22, 1.3)], 0.07, 0.05, 0.05)]):
        p = A.part("coral", uv="prim", seed=10 + i, **dict(cor, tint="#FF9A7A"))
        tapered(A, p, pts, r0, r1, tip)
    brain = A.part("teal", uv="prim", pattern="brain", edge_light=0.45, top_light=0.3, jitter=0.0, ao_floor=0.55,
                   height_grad=False)
    A.lathe(brain, [(0.42, 0.0), (0.46, 0.1), (0.4, 0.26), (0.22, 0.38), (0.0, 0.42)], n=10, cap_bottom=False,
            center=(-0.05, 0.42), matrix=T((0, 0, 0.36)))
    for i, (cx, cy, z0, hs) in enumerate([(0.95, 0.35, 0.12, 1.0), (1.12, 0.12, 0.08, 1.35), (0.8, 0.55, 0.12, 0.8)]):
        sp = A.part("teal", uv="prim", pattern="sponge", cx=cx, cy=cy, ridges=6, edge_light=0.55, top_light=0.3,
                    jitter=0.08, seed=i, ao_floor=0.5, height_grad=False)
        A.lathe(sp, [(0.11, 0.0), (0.12, 0.4 * hs), (0.13, 0.55 * hs), (0.09, 0.56 * hs), (0.0, 0.42 * hs)], n=6,
                cap_bottom=False, center=(cx, cy), matrix=T((0, 0, z0)))
    return A

# ----------------------------------------------------------------- shells


def scallop(A, M, R, seed, ribs=9, tmax=80.0, tint=None):
    """A domed scallop valve lying on the floor: round outline with ears at the hinge,
    highest across its middle, a flat rim (no pleated zig-zag); the ribs are mostly
    painted, with a light corrugation on the middle ring."""
    H = 0.34 * R
    amp = 0.02 * R
    ax = (M.to_3x3() @ Vector((0, 0, 1))).normalized()
    ref = (M.to_3x3() @ Vector((0, 1, 0))).normalized()
    hinge = M @ Vector((0, 0, 0))
    kw = dict(tint=tint) if tint else {}
    part = A.part("shell", uv="prim", pattern="shell", R=R, center=tuple(hinge), axis=tuple(ax), ref=tuple(ref),
                  rib_spacing_deg=2 * tmax / ribs, rib_offset_deg=tmax / ribs, edge_light=0.6, top_light=0.35,
                  jitter=0.0, seed=seed, height_grad=False, ao_floor=0.5, **kw)
    bm = A.bm
    K = 2 * ribs + 1
    rings = []
    for f in (0.5, 1.0):
        ring = []
        for k in range(K):
            th = math.radians(-tmax + 2 * tmax * k / (K - 1))
            side = math.sqrt(max(0.0, 1 - (th / math.radians(tmax)) ** 2))
            rho = R * f * (0.42 + 0.58 * max(math.cos(th), 0.0) ** 0.7)
            if f < 1.0:
                z = H * (0.5 + 0.5 * side) + amp * (1 if k % 2 == 0 else -1) * side
            else:
                z = 0.015
            p = Vector((rho * math.sin(th), rho * math.cos(th), z))
            ring.append(bm.verts.new(M @ p))
        rings.append(ring)
    hv = bm.verts.new(M @ Vector((0, -0.03 * R, H * 0.55)))
    up = tuple(ax)
    uv = lambda v: (v.co.x, v.co.y)
    for k in range(K - 1):
        q = [hv, rings[0][k], rings[0][k + 1]]
        gam._face(bm, q, up, [uv(v) for v in q])
        q = [rings[0][k], rings[1][k], rings[1][k + 1], rings[0][k + 1]]
        gam._face(bm, q, up, [uv(v) for v in q])
    A.claim(part)
    # the two hinge "ears" (auricles): a thin flat wing across the hinge, the scallop's
    # tell-tale outline (it sits under the dome, only its two corners show)
    ear = A.part("shell", uv="prim", pattern="shell", R=R, center=tuple(hinge), axis=tuple(ax), ref=tuple(ref),
                 rib_spacing_deg=6.0, rib_offset_deg=3.0, edge_light=0.6, top_light=0.35, jitter=0.0,
                 seed=seed + 50, height_grad=False, ao_floor=0.5, smooth_angle=0.0, **kw)
    out = [(-0.46 * R, -0.12 * R, 0.0), (0.46 * R, -0.12 * R, 0.0), (0.3 * R, 0.16 * R, 0.0), (-0.3 * R, 0.16 * R, 0.0)]
    A.prism(ear, out, (0, 0, 0.07 * R))
    A.transform([ear["id"]], M)
    return part


def build_ShellCluster():
    A = asset_for("ShellCluster")
    scallop(A, T((-0.18, 0.02, 0.0)) @ Rz(25), 0.42, 1, tint="#F08E78")
    scallop(A, T((0.42, 0.08, 0.0)) @ Rz(-60), 0.3, 2)
    turban = A.part("shell", uv="prim", pattern="turban", center=(0.12, -0.25, 0.0), axis=(0.0, 0.17, 0.98),
                    turns=8.0, band="#9A5A3C", edge_light=0.55, top_light=0.35, jitter=0.0, height_grad=False,
                    ao_floor=0.5)
    A.lathe(turban, [(0.17, -0.02), (0.18, 0.06), (0.15, 0.14), (0.11, 0.22), (0.07, 0.3), (0.0, 0.36)], n=7,
            cap_bottom=False, matrix=T((0.12, -0.25, 0.0)) @ Rx(-10))
    cow = A.part("shell", uv="prim", pattern="cork", edge_light=0.6, top_light=0.4, jitter=0.0,
                 height_grad=False, ao_floor=0.55, tint="#E8B49A", seed=7)     # speckled cowrie
    A.lathe(cow, [(0.12, -0.01), (0.12, 0.05), (0.075, 0.1), (0.0, 0.115)], n=6, cap_bottom=False,
            matrix=T((-0.48, -0.22, 0.0)) @ Rz(30) @ Matrix.Diagonal((1.5, 1.0, 1.0, 1.0)))
    for v in A.bm.verts:
        if v.co.z < 0.0:
            v.co.z = 0.0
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


def to_roblox(v):
    """Blender (x, y, z) -> Roblox (x, z, -y)."""
    return [round(v[0], 4), round(v[2], 4), round(-v[1], 4) + 0.0]


def shared_material(path, name="M_QuaisDecor"):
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
    # alpha=False: the atlases are opaque, and an RGBA file makes importers wire the
    # image into Alpha as well (seen on the FBX reimport)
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


def cell_wall_mat(name="_wall_cells"):
    """The place's blue cell stone, procedural (Voronoi edges) -- a review stand-in only."""
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    geo = nt.nodes.new("ShaderNodeNewGeometry")         # world position: cells in studs
    vo = nt.nodes.new("ShaderNodeTexVoronoi")
    vo.feature = "DISTANCE_TO_EDGE"
    vo.inputs["Scale"].default_value = 0.6
    nt.links.new(geo.outputs["Position"], vo.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.014
    ramp.color_ramp.elements[0].color = (*Q.lin("#18214A"), 1)       # grout
    ramp.color_ramp.elements[1].position = 0.03
    ramp.color_ramp.elements[1].color = (*Q.lin("#34488E"), 1)       # cell (stairs/03)
    nt.links.new(vo.outputs["Distance"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bs.inputs["Base Color"])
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
    bg.inputs["Color"].default_value = (*Q.lin("#4A4F78"), 1)
    bg.inputs["Strength"].default_value = 1.0
    # warm key from the upper LEFT FRONT (the side the painted folds assume), cool fill
    # from the front right; Blender +Y is the props' front, so both shine toward -Y
    for nm, en, rot, col in (("_sun", 3.2, (42, 0, 215), (1.0, 0.94, 0.84)),
                             ("_fill", 0.9, (60, 0, 150), (0.72, 0.8, 1.0))):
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
    """Two tiles: three-quarter (the brief's view) and front, in the place's palette."""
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
                                cell_wall_mat()))
    elif A.pivot == "floor":
        props.append(make_plane("_bd", (big * 3, big * 3), (c.x, c.y, -0.004), (0, 0, 0), _mat("_sand", "#C9B48A")))
        props.append(make_plane("_bd2", (big * 3, big * 2), (c.x, lo.y - 1.2, c.z + big * 0.5),
                                (math.radians(90), 0, 0), cell_wall_mat()))
    else:
        props.append(make_plane("_bd", (big * 3, big * 3), (c.x, c.y, 0.004), (math.radians(180), 0, 0),
                                _mat("_planks", "#8A5C36")))
        props.append(make_plane("_bd2", (big * 3, big * 3), (c.x, lo.y - 1.5, c.z), (math.radians(90), 0, 0),
                                cell_wall_mat()))
    for o in sc.objects:
        if o.type == "MESH" and o not in props:
            o.hide_render = o is not ob
    if A.pivot == "ceiling":                 # in the room the lanterns and the floor light it from below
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
    el3 = {"wall": 14, "floor": 30, "ceiling": -18}[A.pivot]
    elf = {"wall": 4, "floor": 16, "ceiling": -8}[A.pivot]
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
        assets.append(A)
        print("BUILT", n, A.rep0)
    dens1 = Q.pack_shared(assets, margin=0.006)
    atlas = np.zeros((ATLAS, ATLAS, 3))
    hit_all = np.zeros((ATLAS, ATLAS), bool)
    cmap = np.zeros((ATLAS, ATLAS), np.int32)
    owner = -np.ones((ATLAS, ATLAS), np.int32)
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
        owner[hit] = i
        hit_all |= hit
        stats[A.name] = dict(texels=int(hit.sum()), self_overlap_texels=ras["overlap"], clash_texels=clash,
                             density=round(dens1[A.name] * ATLAS, 1))
        print("PAINTED", A.name, stats[A.name])
    # dilate until every texel is filled (the loop stops when nothing grows): unused
    # texels left black bleed into the islands at the low mip levels
    raw_srgb = Q.l2s(Q.dilate(atlas, hit_all, 1024))
    graded = G.grade(Q.l2s(atlas), cmap)
    studio_srgb = Q.dilate(graded, hit_all, 1024)
    save_png(raw_srgb, ATLAS_RAW)
    save_png(studio_srgb, ATLAS_STUDIO)
    cfill = G.fill_classes(cmap, hit_all, 1024)        # every gutter texel gets its island's class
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
            atlas="atlas/QuaisDecor_atlas_studio.png", atlas_render="atlas/QuaisDecor_atlas.png",
            atlas_size=ATLAS, texel_density_px_per_stud=stats[A.name]["density"],
            atlas_texels=stats[A.name]["texels"], uv_self_overlap_texels=stats[A.name]["self_overlap_texels"],
            uv_clash_texels_with_other_props=stats[A.name]["clash_texels"],
            uv_in_range=bool(uvs.min() >= 0 and uvs.max() <= 1),
            mesh_report_quads=A.rep0, materials=len(ob.data.materials),
            render="renders/%s.png" % A.name,
            files={k: os.path.relpath(v, KIT).replace("\\", "/") for k, v in files.items()},
            notes=A.notes,
        )
        if "light_point" in A.extra:
            lp = Vector(A.extra["light_point"]) + A.shift
            rep["light_point_blender"] = [round(x, 4) for x in lp]
        if "beam_seat_design" in A.extra:
            rep["beam_seat_blender"] = [round(x, 4) for x in Vector(A.extra["beam_seat_design"]) + A.shift]
        if "pegs_design" in A.extra:
            rep["pegs_blender"] = [[round(x, 4) for x in Vector(p) + A.shift] for p in A.extra["pegs_design"]]
        with open(os.path.join(outdir, "build_report.json"), "w") as f:
            json.dump(rep, f, indent=2)
        reports.append(rep)
        print("QUAIS_DECOR_REPORT " + json.dumps(dict(name=A.name, tris=tris, budget=A.budget, dims=dims,
                                                      target=A.dims, density=rep["texel_density_px_per_stud"])))
    # BarnacleCluster A, B, C also in one file (decor-direction: "three shapes in one file"),
    # side by side 2.5 studs apart so the importer does not stack them
    bar = [A for A in assets if A.name.startswith("BarnacleCluster_")]
    if len(bar) == 3:
        d = os.path.join(KIT, "BarnacleCluster_ABC")
        os.makedirs(d, exist_ok=True)
        for k, A in enumerate(bar):
            A.obj.location = ((k - 1) * 2.5, 0, 0)
        gam.select_only([A.obj for A in bar], active=bar[0].obj)
        bpy.ops.export_scene.fbx(filepath=os.path.join(d, "BarnacleCluster_ABC.fbx"), use_selection=True,
                                 object_types={"MESH"}, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                                 axis_forward="-Z", axis_up="Y", use_mesh_modifiers=True, mesh_smooth_type="OFF",
                                 path_mode="RELATIVE", embed_textures=False, use_tspace=False,
                                 add_leaf_bones=False, bake_anim=False)
        for A in bar:
            A.obj.location = (0, 0, 0)
    with open(os.path.join(KIT, "_qa", "build_set.json"), "w") as f:
        json.dump(dict(seconds=round(time.time() - t0, 1), atlas=ATLAS, stats=stats,
                       atlas_coverage=round(float(hit_all.mean()), 4)), f, indent=2)
    print("SET_DONE %.1fs coverage %.3f" % (time.time() - t0, hit_all.mean()))
    return reports


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    build_set(argv or NAMES)
