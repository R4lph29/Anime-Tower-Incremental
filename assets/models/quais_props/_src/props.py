"""props.py -- the Les Quais prop kit, one build function per asset.

    blender -b --factory-startup -t 6 -P props.py -- Crate_Wood

Briefs (game-asset-modeling stage 0) live in BRIEFS below and are written next
to each export as brief.json. Sizes are studs (1 Blender unit = 1 stud).
"""
import sys, os, math, json
import bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import quais_lib as Q  # noqa: E402
import gam  # noqa: E402

BRIEFS = {
    "Crate_Wood": dict(
        what="The pickup crate of the Crate Pier: spawns inside the delimited pier zone, the player runs over it.",
        dims=[3.1, 3.1, 3.1], budget=800, track="invented",
        primary_view="gameplay camera, 45-65 deg down, 15-40 studs away: the TOP and two sides must read",
        style="warm wood planks with gaps, darker frame, indigo iron corner caps, turquoise anchor stencil on top"),
    "Crate_Gold": dict(
        what="The rare golden pickup crate: same shape as Crate_Wood, must read as rare at a glance.",
        dims=[3.1, 3.1, 3.1], budget=800, track="invented",
        primary_view="gameplay camera from above, among wooden crates",
        style="gold planks with sheen, amber frame, cream-gold caps with turquoise bolts, star on top, sparkles"),
    "Bollard": dict(
        what="Mooring bollard on the pier edge, rope coils and posts nearby.",
        dims=[2.7, 1.9, 2.42], budget=1500, track="invented",
        primary_view="gameplay camera from above, pier edge",
        style="indigo cast iron, mushroom head, turquoise band, rope loop round the neck"),
    "RopeCoil": dict(
        what="A coil of hemp rope lying on the pier by a bollard or post.",
        dims=[3.6, 2.5, 0.96], budget=1500, track="invented",
        primary_view="from above",
        style="warm hemp, twisted strands, turquoise whipping on the loose end"),
    "CrateStack": dict(
        what="Three to four crates stacked at the pier edge (dressing, not pickups).",
        dims=[6.85, 6.0, 6.2], budget=1500, track="invented",
        primary_view="gameplay camera from above at the pier edge",
        style="same crate language as Crate_Wood, cheaper per crate"),
    "Barrel": dict(
        what="Cargo barrel near the crate stack.",
        dims=[2.1, 2.1, 2.8], budget=1500, track="invented",
        primary_view="from above: the lid and hoops",
        style="warm wood staves, indigo iron hoops, plank lid"),
    "PierBorderPost": dict(
        what="Post that delimits the pick-up zone; carries a rope span to the next post 8 studs along +X.",
        dims=[8.1, 1.32, 3.9], budget=1500, track="invented",
        primary_view="gameplay camera from above along the zone border",
        style="warm wood post on a limestone footing, turquoise cap, indigo band, hemp rope"),
    "PierBorderPost_End": dict(
        what="Same post without the rope span: the last post of a run (the zone's entrance gap).",
        dims=[1.32, 1.32, 3.9], budget=1500, track="invented",
        primary_view="as PierBorderPost",
        style="as PierBorderPost"),
    "LampPost": dict(
        what="Warm harbour lamp on the pier; a PointLight goes at its light spot.",
        dims=[1.7, 1.7, 10.0], budget=1500, track="invented",
        primary_view="gameplay camera from above, lantern must read lit",
        style="limestone plinth, indigo iron pole, turquoise collar, lantern with warm amber glass"),
}


def asset_for(name):
    b = BRIEFS[name]
    return Q.Asset(name, b["budget"], b["dims"], notes=b["style"])

# ----------------------------------------------------------------- crates

FACE_R = {
    "top": Matrix.Rotation(math.radians(90), 4, "Z"),     # top planks run front to back
    "+Y": Matrix.Rotation(math.radians(-90), 4, "X"),
    "-Y": Matrix.Rotation(math.radians(90), 4, "X"),
    "+X": Matrix.Rotation(math.radians(90), 4, "Y") @ Matrix.Rotation(math.radians(90), 4, "Z"),
    "-X": Matrix.Rotation(math.radians(-90), 4, "Y") @ Matrix.Rotation(math.radians(90), 4, "Z"),
}

WOOD = dict(frame="frame", gap="gap", plank="plank", brace="frame", cap="iron")
GOLD = dict(frame="goldframe", gap="goldgap", plank="gold", brace="goldframe", cap="goldcap")


def crate(A, M, S=3.0, st=WOOD, detail="full", top="anchor", seed=0, gold=False, sides=("+Y", "-Y", "+X", "-X"),
          cap_c=None, caps_bottom=True):
    """One crate, S studs on a side, base at its local z = 0, placed by M.
    detail 'full' = the pickup crate (chamfered planks, braces, caps);
    'stack' = the same language with fewer chamfers (dressing)."""
    k = S / 3.0
    h = S / 2.0
    full = detail == "full"
    parts = []
    frame = A.part(st["frame"], pattern="wood", grain=0.55, jitter=0.06, edge_light=0.65, seed=seed * 7 + 1,
                   top_light=0.25, sheen=0.25 if gold else 0)
    gapp = A.part(st["gap"], height_grad=False, edge_light=0.0, ao_floor=0.75, top_light=0.0, uv_scale=0.3)
    caps = A.part(st["cap"], pattern="metal", edge_light=0.8, jitter=0.0, top_light=0.35, ao_floor=0.6)
    parts += [frame, gapp, caps]
    c = 0.12 * k
    A.cbox(frame, (-h, -h, -h), (h, h, h), c)
    mains = [f for f in A.faces_of([frame["id"]]) if f[A.L_edge] == 0 and f.normal.z > -0.5
             and max(abs(x) for x in f.normal) > 0.99]
    fw, depth, wall = 0.26 * k, 0.16 * k, 0.02 * k
    names = {}
    for f in mains:
        n = f.normal.copy()
        key = "top" if n.z > 0.5 else ("+Y" if n.y > 0.5 else "-Y" if n.y < -0.5 else "+X" if n.x > 0.5 else "-X")
        if key != "top" and key not in sides:
            continue
        bmesh.ops.inset_individual(A.bm, faces=[f], thickness=fw, depth=0.0, use_even_offset=True)
        bmesh.ops.inset_individual(A.bm, faces=[f], thickness=wall, depth=-depth, use_even_offset=True)
        A.claim(gapp, [f])
        names[key] = True
    A.claim(frame)
    a = h - c - fw - wall
    z0 = h - depth
    z1 = z0 + 0.11 * k
    npl = 3 if S >= 2.5 else 2
    gw = 0.07 * k
    pw = (2 * a - (npl - 1) * gw) / npl
    plank_ids = {}
    for key in names:
        R = FACE_R[key]
        ids = []
        for i in range(npl):
            pl = A.part(st["plank"], pattern="wood", grain=0.3 if gold else 0.6, jitter=0.07 if gold else 0.16,
                        edge_light=0.6, seed=seed * 31 + len(A.parts), sheen=0.45 if gold else 0,
                        top_light=0.25)
            y0 = -a + i * (pw + gw)
            fs = gam.bm_box(A.bm, (-a, y0, z0), (a, y0 + pw, z1), skip=("bottom", "left", "right"))
            if full:
                A.chamfer(list({e for f in fs for e in f.edges}), 0.03 * k)
            got = A.claim(pl)
            bmesh.ops.transform(A.bm, matrix=R, verts=list({v for f in got for v in f.verts}))
            ids.append(pl["id"])
            parts.append(pl)
        plank_ids[key] = ids
        if key != "top":
            br = A.part(st["brace"], pattern="wood", grain=0.5, jitter=0.05, edge_light=0.7,
                        seed=seed * 13 + len(A.parts), sheen=0.3 if gold else 0, top_light=0.25)
            bw = 0.62 * k
            poly = [(-a, -a, z1), (-a + bw, -a, z1), (a, a, z1), (a - bw, a, z1)]
            A.prism(br, poly, (0, 0, 0.11 * k), c=0.035 * k if full else 0.0, skip_back=True)
            got = A.faces_of([br["id"]])
            bmesh.ops.transform(A.bm, matrix=R, verts=list({v for f in got for v in f.verts}))
            parts.append(br)
    # indigo iron corner caps, a painted bolt on each outer face
    ce, ci = 0.05 * k, 0.46 * k
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                s = (sx, sy, sz)
                if sz < 0 and not caps_bottom:
                    continue
                lo = [(h - ci) if q > 0 else (-h - ce) for q in s]
                hi = [(h + ce) if q > 0 else (-h + ci) for q in s]
                cc = (0.05 * k if full else 0.0) if cap_c is None else cap_c * k
                A.cbox(caps, lo, hi, c=cc)
    if gold and top == "star" and "top" in names:
        # a raised, faceted turquoise gem in the star: a shape change, not only a colour
        gem = A.part("gem", uv="prim", pattern="metal", edge_light=0.9, top_light=0.5, jitter=0.0, ao_floor=0.75,
                     height_grad=False)
        A.lathe(gem, [(0.27 * k, z1 - 0.02), (0.29 * k, z1 + 0.05 * k), (0.19 * k, z1 + 0.15 * k),
                      (0.11 * k, z1 + 0.17 * k)], n=8, phase=math.pi / 8, cap_bottom=False, cap_top=True)
        parts.append(gem)
    ids_all = [p["id"] for p in parts]
    Mf = M @ Matrix.Translation((0, 0, h))
    A.transform(ids_all, Mf)
    R3 = Mf.to_3x3()
    bolt = dict(color="#2FD6C6", rim="#0D5D57") if gold else dict(color="#A4AEEA", rim="#1B1F44")
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                s = (sx, sy, sz)
                if sz < 0 and not caps_bottom:
                    continue
                for ax in range(3):
                    pos = [q * (h + (ce - ci) / 2) for q in s]
                    pos[ax] = s[ax] * (h + ce)
                    nrm = [0, 0, 0]
                    nrm[ax] = s[ax]
                    up = (0, 0, 1) if ax != 2 else (0, 1, 0)
                    A.stamp("bolt", Mf @ Vector(pos), R3 @ Vector(nrm), R3 @ Vector(up), 0.075 * k,
                            pids={caps["id"]}, depth=0.05, **bolt)
    if top and "top" in plank_ids:
        tp = Mf @ Vector((0, 0, z1))
        if top == "anchor":
            A.stamp("anchor", tp, R3 @ Vector((0, 0, 1)), R3 @ Vector((0, 1, 0)), 1.25 * k,
                    pids=set(plank_ids["top"]), depth=0.08, color="#1FA89C", rim="#F3EAD0", rim_w=0.05,
                    alpha=0.95)
        elif top == "star":
            A.stamp("star", tp, R3 @ Vector((0, 0, 1)), R3 @ Vector((0, 1, 0)), 1.55 * k,
                    pids=set(plank_ids["top"]), depth=0.08, color="#FFF7DC", rim="#C86A0E")
    if gold:
        pl_all = set(i for v in plank_ids.values() for i in v)
        spots = [("top", (0.62, -0.62)), ("top", (-0.7, 0.55)), ("+Y", (0.55, 0.45)), ("-Y", (-0.5, -0.4)),
                 ("+X", (-0.5, 0.5)), ("-X", (0.45, -0.5))]
        for key, (u, v) in spots:
            if key not in plank_ids:
                continue
            R = FACE_R[key]
            p = Mf @ (R @ Vector((u * k, v * k, z1)))
            n = R3 @ (R.to_3x3() @ Vector((0, 0, 1)))
            upv = R3 @ (R.to_3x3() @ Vector((0, 1, 0)))
            A.stamp("glint", p, n, upv, 0.26 * k, pids=pl_all, depth=0.08)
    return parts


def build_Crate_Wood():
    A = asset_for("Crate_Wood")
    crate(A, Matrix.Identity(4), 3.0, WOOD, "full", "anchor", seed=1)
    return A


def build_Crate_Gold():
    A = asset_for("Crate_Gold")
    crate(A, Matrix.Identity(4), 3.0, GOLD, "full", "star", seed=1, gold=True)
    return A


# ----------------------------------------------------------------- stack


def build_CrateStack():
    A = asset_for("CrateStack")
    T, Rz = Matrix.Translation, lambda d: Matrix.Rotation(math.radians(d), 4, "Z")
    # two crates on the deck, their touching sides left bare; one on top, turned;
    # a small crate in front of the left one. Front (+Y) faces the pick-up zone.
    crate(A, T((-1.58, -0.15, 0)) @ Rz(3), 3.0, WOOD, "stack", None, seed=2,
          sides=("+Y", "-Y", "-X"), cap_c=0.0)
    crate(A, T((1.58, 0.2, 0)) @ Rz(-5), 3.0, WOOD, "stack", None, seed=3,
          sides=("+Y", "-Y", "+X"), cap_c=0.0)
    crate(A, T((0.15, 0.05, 3.1)) @ Rz(13), 3.0, WOOD, "stack", None, seed=4,
          cap_c=0.035, caps_bottom=False)
    crate(A, T((-1.45, 2.75, 0)) @ Rz(-17), 2.0, WOOD, "stack", None, seed=5,
          sides=("+Y", "+X", "-X"), cap_c=0.0)
    # a rope lashed taut round the two bottom crates (above the small one): reads as
    # secured cargo, so players do not take the stack for pick-ups
    pts2 = []
    for (tx, ty, rz) in ((-1.58, -0.15, 3), (1.58, 0.2, -5)):
        M2 = T((tx, ty, 0)) @ Rz(rz)
        for sx in (-1, 1):
            for sy in (-1, 1):
                v = M2 @ Vector((sx * 1.5, sy * 1.5, 0))
                pts2.append((round(v.x, 5), round(v.y, 5)))
    loop = hull_loop(pts2, z=2.25, off=0.105)
    lash = A.part("rope", uv="prim", pattern="rope", edge_light=0.2, top_light=0.3, jitter=0.0, ao_floor=0.55,
                  twist=int_twist(loop, 2.6), height_grad=False)
    A.sweep(lash, loop, 0.1, n=5, cap0=False, cap1=False)
    return A


def int_twist(pts, twist):
    """Twist rate giving a whole number of strand turns over a closed loop, so the
    loop's closing seam does not show a jump in the strands."""
    L = sum((pts[i + 1] - pts[i]).length for i in range(len(pts) - 1))
    return max(1, round(L * twist)) / L


def hull_loop(pts2, z, off):
    """A closed path hugging the convex hull of pts2 at height z, offset by off,
    bending round each corner in steps of at most 45 degrees (no pinched tube)."""
    pts = sorted(set(pts2))
    cr = lambda o, a, b: (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, up = [], []
    for q in pts:
        while len(lo) >= 2 and cr(lo[-2], lo[-1], q) <= 1e-9:
            lo.pop()
        lo.append(q)
    for q in reversed(pts):
        while len(up) >= 2 and cr(up[-2], up[-1], q) <= 1e-9:
            up.pop()
        up.append(q)
    H = [Vector((x, y, 0)) for x, y in lo[:-1] + up[:-1]]           # counter-clockwise
    out = []
    nh = len(H)
    for i in range(nh):
        a, b, c = H[i - 1], H[i], H[(i + 1) % nh]
        d0, d1 = (b - a).normalized(), (c - b).normalized()
        n0, n1 = Vector((d0.y, -d0.x, 0)), Vector((d1.y, -d1.x, 0))
        ang = math.atan2(n0.cross(n1).z, n0.dot(n1))
        if abs(ang) < math.radians(15):          # a shallow turn: one point on the bisector
            out.append(b + (n0 + n1).normalized() * (off / math.cos(ang / 2)) + Vector((0, 0, z)))
            continue
        steps = max(1, math.ceil(abs(ang) / math.radians(45)))
        a0 = math.atan2(n0.y, n0.x)
        for j in range(steps + 1):
            t = a0 + ang * j / steps
            out.append(b + Vector((math.cos(t), math.sin(t), 0)) * off + Vector((0, 0, z)))
    out.append(out[0].copy())
    return out

# ----------------------------------------------------------------- bollard


def build_Bollard():
    A = asset_for("Bollard")
    body = A.part("iron", uv="prim", pattern="metal", edge_light=0.8, top_light=0.4, jitter=0.0, ao_floor=0.55,
                  streak=0.55)
    prof = [(0.95, 0.00), (0.95, 0.14), (0.86, 0.22), (0.62, 0.25), (0.55, 0.33), (0.50, 0.55),
            (0.46, 1.42), (0.43, 1.60), (0.50, 1.70), (0.74, 1.86), (0.80, 1.98), (0.80, 2.13),
            (0.71, 2.25), (0.44, 2.36), (0.0, 2.42)]
    A.lathe(body, prof, n=16, cap_bottom=False)
    band = A.part("turq", uv="prim", pattern="metal", edge_light=0.6, top_light=0.3, jitter=0.0, streak=0.4)
    A.lathe(band, [(0.45, 1.16), (0.53, 1.19), (0.53, 1.33), (0.45, 1.36)], n=16, cap_bottom=False, cap_top=False)
    rope = A.part("rope", uv="prim", pattern="rope", edge_light=0.25, top_light=0.25, jitter=0.0,
                  ao_floor=0.55, twist=round(2 * math.pi * 0.55 * 2.6) / (2 * math.pi * 0.55), height_grad=False)
    A.ring(rope, (0, 0, 1.58), 0.55, 0.12, n_major=16, n_minor=6)
    tail = A.part("rope", uv="prim", pattern="rope", edge_light=0.25, top_light=0.25, jitter=0.0,
                  ao_floor=0.55, twist=2.6, height_grad=False, aux_bands=[(2.21, 2.46, "turq")], fray=(2.56, 3.06))
    # the tail starts buried in the neck ring, running along it, so its open end is
    # enclosed by the ring tube (no hole showing the iron behind)
    a0 = math.radians(-40)
    pts = [(0.55 * math.cos(a0), 0.55 * math.sin(a0), 1.58), (0.52, -0.12, 1.55), (0.66, -0.2, 1.38), (0.78, -0.26, 1.05), (0.86, -0.3, 0.62),
           (0.94, -0.33, 0.36), (1.06, -0.36, 0.30), (1.22, -0.42, 0.19), (1.42, -0.55, 0.12), (1.62, -0.78, 0.12)]
    A.sweep(tail, pts, 0.115, n=6, cap0=False, cap1=True)
    for kk in range(6):
        a = math.radians(30 + 60 * kk)
        A.stamp("bolt", (0.76 * math.cos(a), 0.76 * math.sin(a), 0.235), (0, 0, 1), (0, 1, 0), 0.07,
                pids={body["id"]}, depth=0.08, color="#A4AEEA", rim="#1B1F44")
    return A

# ----------------------------------------------------------------- rope coil


def coil_path(R=1.05, r=0.16, turns=2.0, spiral_turns=2.1, inner=0.36):
    pts = []
    # tail on the deck, leading into the bottom of the coil (listed from the free end)
    tail = [(2.25, -1.02, r), (1.95, -1.16, r), (1.62, -1.12, r), (1.36, -0.92, r), (1.18, -0.55, r)]
    pts += [Vector(p) for p in tail]
    seg = 18
    for i in range(int(turns * seg) + 1):
        t = i / seg
        a = -0.25 + 2 * math.pi * t
        pts.append(Vector((R * math.cos(a), R * math.sin(a), r + 2 * r * t)))
    ztop = r + 2 * r * turns
    a0 = -0.25 + 2 * math.pi * turns
    n = int(spiral_turns * 15)
    for i in range(1, n + 1):
        t = i / n
        rad = R - (R - inner) * t
        a = a0 + 2 * math.pi * spiral_turns * t
        pts.append(Vector((rad * math.cos(a), rad * math.sin(a), ztop)))
    return pts


def build_RopeCoil():
    A = asset_for("RopeCoil")
    rope = A.part("rope", uv="prim", pattern="rope", edge_light=0.2, top_light=0.3, jitter=0.0, ao_floor=0.45,
                  twist=2.4, height_grad=False, aux_bands=[(0.32, 0.6, "turq")], fray=(-0.1, 0.2))
    pts = coil_path()
    # the free end is at v = 0: the band sits just behind the frayed tip
    A.sweep(rope, pts, 0.16, n=6, cap0=True, cap1=True)
    return A

# ----------------------------------------------------------------- barrel


def build_Barrel():
    A = asset_for("Barrel")
    H, Re, Rm = 2.8, 0.84, 1.0
    r = lambda z: Re + (Rm - Re) * (1 - ((z - H / 2) / (H / 2)) ** 2)
    zs = [0.0, 0.2, 0.45, 0.75, 1.05, 1.4, 1.75, 2.05, 2.35, 2.6, 2.8]
    prof = [(r(z), z) for z in zs] + [(Re - 0.1, 2.8), (Re - 0.1, 2.7)]
    staves = A.part("plank", uv="prim", pattern="staves", staves=16, stave_phase=0.5, edge_light=0.55,
                    top_light=0.25, jitter=0.0, seed=3)
    A.lathe(staves, prof, n=16, cap_bottom=False, cap_top=False)
    lid = A.part("frame", pattern="wood", grain_axis=(1, 0, 0), boards=((0, 1, 0), 0.5), edge_light=0.3,
                 top_light=0.15, jitter=0.0, seed=8, grain=0.45)
    A.lathe(lid, [(Re - 0.1, 2.7), (0.0, 2.7)], n=16, cap_bottom=False, cap_top=False)
    for z0, z1 in ((0.13, 0.39), (0.71, 0.95), (1.85, 2.09), (2.41, 2.66)):
        hoop = A.part("iron", uv="prim", pattern="metal", edge_light=0.85, top_light=0.4, jitter=0.0, streak=0.5)
        A.lathe(hoop, [(r(z0) - 0.03, z0), (r(z0) + 0.07, z0 + 0.035), (r(z1) + 0.07, z1 - 0.035),
                       (r(z1) - 0.03, z1)], n=16, cap_bottom=False, cap_top=False)
    A.stamp("bolt", (0.38, -0.22, 2.7), (0, 0, 1), (0, 1, 0), 0.11, pids={lid["id"]}, depth=0.05,
            color="#6E4426", rim="#2E1A0C", glint=0.0)
    return A

# ----------------------------------------------------------------- border post


def border_post(A, rope_span=True, span=8.0):
    stone = A.part("stone", pattern="stone", edge_light=0.65, top_light=0.25, jitter=0.0, ao_floor=0.5)
    A.cbox(stone, (-0.66, -0.66, 0.0), (0.66, 0.66, 0.32), c=0.07, skip=("bottom",))
    post = A.part("plank", pattern="wood", grain_axis=(0, 0, 1), grain=0.6, edge_light=0.6, top_light=0.2,
                  jitter=0.0, seed=4)
    A.cbox(post, (-0.45, -0.45, 0.25), (0.45, 0.45, 3.42), c=0.09, skip=("bottom",))
    band = A.part("iron", pattern="metal", edge_light=0.85, top_light=0.4, jitter=0.0)
    A.cbox(band, (-0.5, -0.5, 2.98), (0.5, 0.5, 3.16), c=0.035)
    cap = A.part("turq", uv="prim", pattern="metal", edge_light=0.7, top_light=0.35, jitter=0.0)
    q = math.sqrt(2)
    A.lathe(cap, [(0.5 * q, 3.36), (0.56 * q, 3.42), (0.56 * q, 3.54), (0.5 * q, 3.6), (0.0, 3.9)],
            n=4, phase=math.pi / 4, cap_bottom=True)
    rope = A.part("rope", uv="prim", pattern="rope", edge_light=0.2, top_light=0.3, jitter=0.0, ao_floor=0.55,
                  twist=2.6, height_grad=False)
    # a rope wrapped round the post under the band: a rounded square whose bend
    # radius (0.26) is larger than the tube radius, so the corners do not pinch;
    # it starts and closes mid +X side, under the span rope that leaves there
    zl, rr, Rc = 2.72, 0.115, 0.26
    hw = 0.45 + rr + 0.012
    loop = [Vector((hw, 0.0, zl))]
    for sx, sy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        cx, cy = sx * (hw - Rc), sy * (hw - Rc)
        for d in (0, 22.5, 45, 67.5, 90):
            a = math.radians(a0 + d)
            loop.append(Vector((cx + Rc * math.cos(a), cy + Rc * math.sin(a), zl)))
    loop.append(loop[0].copy())
    rope["twist"] = int_twist(loop, 2.6)
    A.sweep(rope, loop, rr, n=6, cap0=False, cap1=False)
    if rope_span:
        span_p = A.part("rope", uv="prim", pattern="rope", edge_light=0.2, top_light=0.3, jitter=0.0,
                        ao_floor=0.6, twist=2.6, height_grad=False)
        x0, x1, sag, n = 0.5, span - 0.5, 0.75, 14
        pts = []
        for i in range(n + 1):
            t = i / n
            x = x0 + (x1 - x0) * t
            pts.append(Vector((x, 0.0, zl - sag * (1 - (2 * t - 1) ** 2))))
        A.sweep(span_p, pts, 0.14, n=6, cap0=False, cap1=True)
    return A


def build_PierBorderPost():
    return border_post(asset_for("PierBorderPost"), True)


def build_PierBorderPost_End():
    return border_post(asset_for("PierBorderPost_End"), False)

# ----------------------------------------------------------------- lamp post


def build_LampPost():
    A = asset_for("LampPost")
    stone = A.part("stone", pattern="stone", edge_light=0.65, top_light=0.25, jitter=0.0, ao_floor=0.5)
    A.cbox(stone, (-0.85, -0.85, 0.0), (0.85, 0.85, 0.62), c=0.08, skip=("bottom",))
    stone2 = A.part("stone", pattern="stone", edge_light=0.65, top_light=0.25, jitter=0.0, ao_floor=0.5, seed=5)
    A.cbox(stone2, (-0.66, -0.66, 0.6), (0.66, 0.66, 0.92), c=0.06, skip=("bottom",))
    pole = A.part("iron", uv="prim", pattern="metal", edge_light=0.8, top_light=0.4, jitter=0.0, ao_floor=0.55,
                  streak=0.55)
    A.lathe(pole, [(0.54, 0.9), (0.54, 1.04), (0.45, 1.16), (0.37, 1.36), (0.32, 1.64), (0.30, 7.2),
                   (0.42, 7.36), (0.42, 7.5), (0.33, 7.62), (0.33, 7.72)], n=12, cap_bottom=False, cap_top=False)
    for z0 in (1.6, 7.0):
        col = A.part("turq", uv="prim", pattern="metal", edge_light=0.7, top_light=0.35, jitter=0.0, streak=0.4)
        A.lathe(col, [(0.31, z0), (0.41, z0 + 0.05), (0.41, z0 + 0.19), (0.31, z0 + 0.24)], n=12,
                cap_bottom=False, cap_top=False)
    s = 1.12                                   # lantern width scale (heights unchanged)
    frame = A.part("iron", pattern="metal", edge_light=0.85, top_light=0.4, jitter=0.0, seed=2)
    A.cbox(frame, (-0.62 * s, -0.62 * s, 7.7), (0.62 * s, 0.62 * s, 7.86), c=0.04)
    A.cbox(frame, (-0.66 * s, -0.66 * s, 9.2), (0.66 * s, 0.66 * s, 9.34), c=0.04)
    g = 0.49 * s
    for sx in (-1, 1):
        for sy in (-1, 1):
            A.cbox(frame, (sx * g - 0.085, sy * g - 0.085, 7.84), (sx * g + 0.085, sy * g + 0.085, 9.22), c=0.025,
                   skip=("top", "bottom"))
    gl = 0.47 * s
    glass = A.part("glass", pattern="glass", glow_center=(0, 0, 8.53), glow_r=0.62 * s, edge_light=0.0,
                   top_light=0.0, height_grad=False, ao_floor=1.0, jitter=0.0)
    A.cbox(glass, (-gl, -gl, 7.84), (gl, gl, 9.22), skip=("top", "bottom"))
    roof = A.part("iron", uv="prim", pattern="metal", edge_light=0.85, top_light=0.4, jitter=0.0, seed=3)
    q = math.sqrt(2) * s
    A.lathe(roof, [(0.7 * q, 9.32), (0.72 * q, 9.4), (0.3 * q, 9.72), (0.13 * q, 9.76)], n=4,
            phase=math.pi / 4, cap_bottom=True, cap_top=False)
    fin = A.part("brass", uv="prim", pattern="metal", edge_light=0.7, top_light=0.35, jitter=0.0)
    A.lathe(fin, [(0.13, 9.72), (0.2, 9.8), (0.21, 9.88), (0.12, 9.96), (0.0, 10.0)], n=8, cap_bottom=False)
    for nrm in ((0, 1, 0), (0, -1, 0), (1, 0, 0), (-1, 0, 0)):
        p = Vector((0, 0, 8.53)) + Vector(nrm) * gl
        A.stamp("bars", p, nrm, (0, 0, 1), s, pids={glass["id"]}, depth=0.05)
    A.extra["manifest"] = dict(light_spot_blender=[0, 0, 8.53])
    return A


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for name in argv:
        A = globals()["build_" + name]()
        Q.run(A)
