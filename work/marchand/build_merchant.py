"""Desert Merchant (salle 132, zone 2 Helion Sands). Original hooded merchant, voxel collectible figurine.

1 unit = 1 stud, Z up, faces -Y, origin between the feet, soles at Z = 0.
Character left = +X (viewer's right in the front view).

blender --background --python build_merchant.py -- <blockout|final> <out_dir>
"""
import bpy, bmesh, sys, os, json, math
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
STAGE = argv[0] if argv else "final"
OUT = os.path.abspath(argv[1]) if len(argv) > 1 else os.path.dirname(os.path.abspath(__file__))
BLOCKOUT = STAGE == "blockout"
REN = os.path.join(OUT, "renders")
TEX = os.path.join(OUT, "textures")
os.makedirs(REN, exist_ok=True)
os.makedirs(TEX, exist_ok=True)
D = math.radians
TILE = 1.5  # studs covered by one fabric texture repeat
BEVEL_ANGLE = D(20)  # only edges sharper than this get bevelled

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.name = "Desert_Merchant"


# ---------------------------------------------------------------- collections
def coll(name, parent):
    c = bpy.data.collections.new(name)
    parent.children.link(c)
    return c


C_ROOT = coll("Desert_Merchant", scene.collection)
C_HOOD = coll("Hood", C_ROOT)
C_FACE = coll("Face", C_ROOT)
C_EYES = coll("Eyes", C_ROOT)
C_TORSO = coll("Torso", C_ROOT)
C_ROBE = coll("Robe", C_ROOT)
C_ARML = coll("LeftArm", C_ROOT)
C_ARMR = coll("RightArm", C_ROOT)
C_HANDL = coll("LeftHand", C_ROOT)
C_HANDR = coll("RightHand", C_ROOT)
C_BELT = coll("Belt", C_ROOT)
C_ACC = coll("Accessories", C_ROOT)
C_BOOTS = coll("Boots", C_ROOT)
C_PRES = coll("Presentation", scene.collection)

# ------------------------------------------------------------------ materials
PAL = {
    "robe": "#29243D", "secondary": "#403452", "shadow": "#191629", "face": "#080710",
    "gold": "#DCA64C", "gold_pale": "#FFD477", "gold_dark": "#8C6326", "turquoise": "#28B9AD",
    "eye": "#FFDC68", "eye_edge": "#F29A2E", "leather": "#65432F", "leather_dark": "#3F2A1E",
    "glove": "#211B2C",
    "sand": "#C9A672", "sand_top": "#D9BA86", "grey": "#8C8C8C", "avatar": "#B5B5B5",
}


def hex_srgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]


def lin(c):
    return [(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c]


def save_img(name, px):
    h, w = px.shape[0], px.shape[1]
    img = bpy.data.images.new(name, w, h, alpha=False)
    img.pixels.foreach_set(px.astype(np.float32).ravel())
    img.filepath_raw = os.path.join(TEX, name + ".png")
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def squares_image(name, base, amp=1.0, n=256, seed=11):
    """Subtle square-on-square fabric weave: low-contrast squares with an inset counter-square."""
    rng = np.random.default_rng(seed)
    mult = np.ones((n, n), np.float32)
    yy, xx = np.mgrid[0:n, 0:n]

    def sq(cx, cy, s, d):
        mult[(((xx - cx) % n) < s) & (((yy - cy) % n) < s)] = 1.0 + d

    for _ in range(10):
        cx, cy = rng.integers(0, n, 2)
        s = int(rng.integers(30, 88))
        d = float(rng.choice([-1, 1])) * float(rng.uniform(0.06, 0.1)) * amp
        sq(cx, cy, s, d)
        i = int(s * 0.25)
        sq(cx + i, cy + i, s - 2 * i, -d * 0.9)
    px = np.ones((n, n, 4), np.float32)
    for i in range(3):
        px[..., i] = np.clip(base[i] * mult, 0, 1)
    return save_img(name, px)


def embroidery_image(name, base, gold, gold_dark, n=128):
    """One square tile of the band: gold borders, a diamond with a solid core, stepped pyramids between."""
    v, u = (np.mgrid[0:n, 0:n] + 0.5) / n
    px = np.ones((n, n, 4), np.float32)
    px[..., :3] = base
    border = ((v > 0.07) & (v < 0.13)) | ((v > 0.87) & (v < 0.93))
    dia = np.abs(u - 0.5) / 0.3 + np.abs(v - 0.5) / 0.3
    ring = (dia > 0.72) & (dia < 0.98)
    core = dia < 0.36
    d_edge = np.minimum(u, 1 - u)
    steps = np.maximum(0, 3 - np.floor(d_edge / 0.05)) * 0.065
    pyr = ((v > 0.13) & (v < 0.13 + steps)) | ((v < 0.87) & (v > 0.87 - steps))
    px[border | ring | pyr, :3] = gold
    px[core, :3] = gold_dark
    return save_img(name, px)


MATS = {}


def make_mat(key, hexcol, rough=0.8, metallic=0.0, image=None, emit=None, emit_strength=0.0):
    m = bpy.data.materials.new("Merchant_" + key)
    if not m.node_tree:
        m.use_nodes = True
    nt = m.node_tree
    bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        nt.links.new(bsdf.outputs[0], out.inputs[0])
    s = hex_srgb(hexcol)
    bsdf.inputs["Base Color"].default_value = lin(s) + [1]
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metallic
    if emit is not None:
        bsdf.inputs["Emission Color"].default_value = lin(hex_srgb(emit)) + [1]
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    m.diffuse_color = lin(s) + [1]
    if image is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = image
        tex.location = (-320, 300)
        tex.interpolation = "Closest"
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    MATS[key] = m
    return m


S = hex_srgb
if BLOCKOUT:
    make_mat("grey", PAL["grey"], 0.9)
else:
    make_mat("robe", PAL["robe"], image=squares_image("Merchant_robe_weave", S(PAL["robe"]), 0.8))
    make_mat("secondary", PAL["secondary"], image=squares_image("Merchant_secondary_weave", S(PAL["secondary"]), 0.8, seed=5))
    make_mat("shadow", PAL["shadow"], 0.9, image=squares_image("Merchant_shadow_weave", S(PAL["shadow"]), 0.9, seed=7))
    make_mat("face", PAL["face"], 0.95)
    make_mat("emb_robe", PAL["robe"], image=embroidery_image("Merchant_embroidery_robe", S(PAL["robe"]), S(PAL["gold"]), S(PAL["gold_dark"])))
    make_mat("emb_secondary", PAL["secondary"], image=embroidery_image("Merchant_embroidery_secondary", S(PAL["secondary"]), S(PAL["gold"]), S(PAL["gold_dark"])))
    make_mat("gold", PAL["gold"], 0.4, 0.6)
    make_mat("gold_pale", PAL["gold_pale"], 0.28, 0.6)
    make_mat("gold_dark", PAL["gold_dark"], 0.55, 0.55)
    make_mat("turquoise", PAL["turquoise"], 0.18, 0.0, emit=PAL["turquoise"], emit_strength=0.15)
    make_mat("eye", PAL["eye"], 0.5, emit=PAL["eye"], emit_strength=9.0)
    make_mat("eye_edge", PAL["eye_edge"], 0.5, emit=PAL["eye_edge"], emit_strength=3.5)
    make_mat("leather", PAL["leather"], 0.7, image=squares_image("Merchant_leather_grain", S(PAL["leather"]), 1.0, seed=3))
    make_mat("leather_dark", PAL["leather_dark"], 0.75)
    make_mat("glove", PAL["glove"], 0.75, image=squares_image("Merchant_glove_weave", S(PAL["glove"]), 0.8, seed=9))
make_mat("sand", PAL["sand"], 0.9)
make_mat("sand_top", PAL["sand_top"], 0.9)
make_mat("plinth_gold", PAL["gold"], 0.4, 0.6)
make_mat("plinth_turq", PAL["turquoise"], 0.3)
make_mat("avatar", PAL["avatar"], 0.9)
PRES_KEYS = ("sand", "sand_top", "plinth_gold", "plinth_turq", "avatar")


def M(key):
    if BLOCKOUT and key not in PRES_KEYS:
        return MATS["grey"]
    return MATS[key]


# ------------------------------------------------------------------ geometry
def hexa(b, t):
    """Eight corners from a bottom and a top rectangle: (x0, x1, y0, y1, z)."""
    v = []
    for (x0, x1, y0, y1, z) in (b, t):
        v += [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]
    f = [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return v, f


def box(x0, x1, y0, y1, z0, z1):
    return hexa((x0, x1, y0, y1, z0), (x0, x1, y0, y1, z1))


def prism(poly, axis, a0, a1):
    """Polygon (u, v) extruded along an axis. X: (y, z), Y: (x, z), Z: (x, y)."""
    def p(u, v, a):
        return {"X": (a, u, v), "Y": (u, a, v), "Z": (u, v, a)}[axis]
    n = len(poly)
    v = [p(u, w, a0) for u, w in poly] + [p(u, w, a1) for u, w in poly]
    f = [tuple(range(n)), tuple(range(n, 2 * n))]
    f += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return v, f


def ring_prism(outer, inner, axis, a0, a1):
    """A flat frame (outer outline minus inner outline, same point count) extruded along an axis."""
    def p(u, v, a):
        return {"X": (a, u, v), "Y": (u, a, v), "Z": (u, v, a)}[axis]
    n = len(outer)
    v = [p(u, w, a0) for u, w in outer] + [p(u, w, a0) for u, w in inner] + \
        [p(u, w, a1) for u, w in outer] + [p(u, w, a1) for u, w in inner]
    f = []
    for i in range(n):
        j = (i + 1) % n
        f.append((i, j, n + j, n + i))                    # front face of the frame
        f.append((2 * n + i, 3 * n + i, 3 * n + j, 2 * n + j))  # back face
        f.append((i, 2 * n + i, 2 * n + j, j))            # outer wall
        f.append((n + i, n + j, 3 * n + j, 3 * n + i))    # inner wall
    return v, f


def sweep(pts, radii, sides=8, normal=(0, 0, 1), phase=0.0, closed=False):
    """Faceted tube through `pts`; radii are (in-plane, along-normal) half sizes."""
    pts = [Vector(p) for p in pts]
    nrm = Vector(normal).normalized()
    v, f = [], []
    n = len(pts)
    for i, p in enumerate(pts):
        if closed:
            t = (pts[(i + 1) % n] - pts[(i - 1) % n]).normalized()
        else:
            t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        b = nrm.cross(t)
        if b.length < 1e-6:
            b = Vector((1, 0, 0)).cross(t)
        b.normalize()
        n2 = t.cross(b).normalized()
        w, th = radii[i]
        for k in range(sides):
            a = phase + 2 * math.pi * k / sides
            v.append(tuple(p + b * (math.cos(a) * w) + n2 * (math.sin(a) * th)))
    segs = n if closed else n - 1
    for i in range(segs):
        i2 = (i + 1) % n
        for k in range(sides):
            a, b2 = i * sides + k, i * sides + (k + 1) % sides
            f.append((a, b2, i2 * sides + (k + 1) % sides, i2 * sides + k))
    if not closed:
        f.append(tuple(range(sides)))
        f.append(tuple(range((n - 1) * sides, n * sides)))
    return v, f


def rect_sweep(pts, hw, hd, normal, closed=False):
    """Rectangular-section sweep: half width (in-plane) and half depth (along normal), per point or scalar."""
    n = len(pts)
    hw = hw if isinstance(hw, (list, tuple)) else [hw] * n
    hd = hd if isinstance(hd, (list, tuple)) else [hd] * n
    return sweep(pts, [(hw[i] * 1.4142, hd[i] * 1.4142) for i in range(n)], 4, normal, math.pi / 4, closed)


def limb(a, b, ra, rb, normal=(0, 1, 0)):
    """Rectangular tapered block from a to b. ra, rb are (half width, half depth)."""
    return rect_sweep([a, b], [ra[0], rb[0]], [ra[1], rb[1]], normal)


def ring_tube(rings, cyclic=False, caps=True):
    """Quads between consecutive loops of equal point count; cyclic closes the loop list (a torus-like band)."""
    K = len(rings[0])
    v = [tuple(p) for r in rings for p in r]
    f = []
    nr = len(rings)
    for r in range(nr if cyclic else nr - 1):
        r2 = (r + 1) % nr
        for k in range(K):
            k2 = (k + 1) % K
            f.append((r * K + k, r * K + k2, r2 * K + k2, r2 * K + k))
    if caps and not cyclic:
        f.append(tuple(reversed(range(K))))
        f.append(tuple(range((nr - 1) * K, nr * K)))
    return v, f


def trapezoid(wt, wb, ht, hb, ct, cb):
    """Chamfered trapezoid in (b, u): wt/wb half widths at the top/bottom, ht/hb heights above/below, ct/cb chamfers."""
    C = [(wt, ht), (wb, -hb), (-wb, -hb), (-wt, ht)]
    ch = [ct, cb, cb, ct]
    out = []
    for i in range(4):
        c, pv, nx = Vector(C[i]), Vector(C[i - 1]), Vector(C[(i + 1) % 4])
        out.append(tuple(c + (pv - c).normalized() * ch[i]))
        out.append(tuple(c + (nx - c).normalized() * ch[i]))
    return out


def loft(rings):
    """Closed solid through horizontal chamfered rectangles: (z, half width, front y, back y, chamfer)."""
    K = 8
    v, f = [], []
    for (z, w, yf, yb, c) in rings:
        c = min(c, w * 0.9, (yb - yf) * 0.45)
        pts = [(w - c, yf), (w, yf + c), (w, yb - c), (w - c, yb), (-(w - c), yb), (-w, yb - c), (-w, yf + c), (-(w - c), yf)]
        v += [(x, y, z) for x, y in pts]
    n = len(rings)
    for r in range(n - 1):
        for k in range(K):
            a, b = r * K + k, r * K + (k + 1) % K
            f.append((a, b, b + K, a + K))
    f.append(tuple(reversed(range(K))))
    f.append(tuple(range((n - 1) * K, n * K)))
    return v, f


def gem(center, r, depth, axis_dir=(0, -1, 0), sides=8, table=0.55):
    """Faceted cabochon: octagonal girdle, smaller flat table toward axis_dir, short pavilion behind."""
    c = Vector(center)
    a = Vector(axis_dir).normalized()
    u = Vector((0, 0, 1)) if abs(a.z) < 0.9 else Vector((1, 0, 0))
    u = (u - a * u.dot(a)).normalized()
    w = a.cross(u)
    v = []
    for k in range(sides):
        ang = 2 * math.pi * (k + 0.5) / sides
        v.append(tuple(c + (u * math.cos(ang) + w * math.sin(ang)) * r))
    for k in range(sides):
        ang = 2 * math.pi * (k + 0.5) / sides
        v.append(tuple(c + a * depth + (u * math.cos(ang) + w * math.sin(ang)) * r * table))
    v.append(tuple(c - a * depth * 0.6))
    f = [tuple(range(sides, 2 * sides))]
    for k in range(sides):
        j = (k + 1) % sides
        f.append((k, j, sides + j, sides + k))
        f.append((j, k, 2 * sides))
    return v, f


def wpos(e):
    p = Vector((0, 0, 0))
    while e is not None:
        p += e.location
        e = e.parent
    return p


def emp(name, parent, world=(0, 0, 0), c=None):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = 0.35
    e.empty_display_type = "PLAIN_AXES"
    (c or C_ROOT).objects.link(e)
    e.parent = parent
    e.location = Vector(world) - (wpos(parent) if parent else Vector())
    return e


PARTS = []


def set_uv(bm, uvmode, offset=Vector()):
    """Box projection at a constant stud scale, or a band mapping that fits a texture tile to a band height."""
    uv = bm.loops.layers.uv.verify()
    if uvmode is None:
        for face in bm.faces:
            n = face.normal
            a = max(range(3), key=lambda i: abs(n[i]))
            i, j = [k for k in range(3) if k != a]
            for lp in face.loops:
                co = lp.vert.co + offset
                lp[uv].uv = (co[i] / TILE, co[j] / TILE)
        return
    if uvmode[0] == "fn":
        # per-vertex function of (world co, face normal) -> (u, v) or None; u wraps with period uvmode[2]
        fn, period = uvmode[1], uvmode[2]
        for face in bm.faces:
            uvs = [fn(lp.vert.co + offset, face.normal) for lp in face.loops]
            if any(x is None for x in uvs):
                for lp in face.loops:
                    lp[uv].uv = (0.5, 0.03)
                continue
            us = [x[0] for x in uvs]
            if max(us) - min(us) > period / 2:
                uvs = [(x[0] + period if x[0] < period / 2 else x[0], x[1]) for x in uvs]
            for lp, x in zip(face.loops, uvs):
                lp[uv].uv = x
        return
    if uvmode[0] == "fit":
        # tapered strip: v runs 0..1 from the inner edge to the outer edge at every height, u along it
        _, it, ib, ot, ob, h = (uvmode[0],) + tuple(Vector(x) for x in uvmode[1:5]) + (uvmode[5],)
        Ld = (it - ib)
        ln = Ld.length
        Ld.normalize()
        for face in bm.faces:
            flat = abs(face.normal.y) > 0.6
            for lp in face.loops:
                co = lp.vert.co + offset
                q = Vector((co.x, 0, co.z))
                t = max(0.0, min(1.0, (q - ib).dot(Ld) / ln))
                pin = ib + (it - ib) * t
                pout = ob + (ot - ob) * t
                wv = pout - pin
                v = (q - pin).dot(wv) / max(wv.length_squared, 1e-9)
                lp[uv].uv = ((q - ib).dot(Ld) / h, v) if flat else (0.5, 0.03)
        return
    _, A, h = uvmode
    A = Vector(A).normalized()
    v0 = min((x.co + offset).dot(A) for x in bm.verts)
    for face in bm.faces:
        n = face.normal
        if abs(n.dot(A)) < 0.6:
            T = n.cross(A).normalized()
            for lp in face.loops:
                co = lp.vert.co + offset
                lp[uv].uv = (co.dot(T) / h, (co.dot(A) - v0) / h)
        else:
            for lp in face.loops:
                lp[uv].uv = (0.5, 0.03)


def build_mesh(name, vf, bevel, seg):
    v, f = vf
    me = bpy.data.meshes.new(name)
    me.from_pydata(v, [], f)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel > 0:
        edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > BEVEL_ANGLE]
        if edges:
            bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=seg, profile=0.5,
                            affect="EDGES", clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return me, bm


def P(name, vf, mat, parent, c, bevel=0.03, seg=1, detail=False, uv=None):
    """One named block. Coordinates are WORLD coordinates (pivots carry no rotation at rest)."""
    if BLOCKOUT and detail:
        return None
    me, bm = build_mesh(name, vf, bevel, seg)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-4, edges=bm.edges[:])
    lo = Vector((min(x.co.x for x in bm.verts), min(x.co.y for x in bm.verts), min(x.co.z for x in bm.verts)))
    hi = Vector((max(x.co.x for x in bm.verts), max(x.co.y for x in bm.verts), max(x.co.z for x in bm.verts)))
    ctr = (lo + hi) / 2
    set_uv(bm, uv)
    bmesh.ops.translate(bm, verts=bm.verts, vec=-ctr)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    c.objects.link(ob)
    ob.parent = parent
    ob.location = ctr - wpos(parent)
    me.materials.append(M(mat))
    PARTS.append(ob)
    return ob


def world_center(ob):
    return wpos(ob.parent) + ob.location


def reuv(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-4, edges=bm.edges[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    set_uv(bm, None, world_center(ob))
    bm.to_mesh(ob.data)
    bm.free()


N = "Merchant_"
# ------------------------------------------------------------------- skeleton
ROOT = emp("Desert_Merchant_Root", None, (0, 0, 0))
BODY = emp(N + "Body_PIV", ROOT, (0, 0, 1.95), C_TORSO)
HEAD = emp(N + "Head_PIV", BODY, (0, 0.05, 3.9), C_HOOD)
SH = {s: Vector((s * 0.66, 0.0, 3.82)) for s in (1, -1)}
EL = {s: Vector((s * 0.86, 0.08, 2.92)) for s in (1, -1)}
WR = {s: Vector((s * 0.8, -0.55, 2.22)) for s in (1, -1)}
ARM = {s: emp(N + ("LeftArm_PIV" if s > 0 else "RightArm_PIV"), BODY, SH[s], C_ARML if s > 0 else C_ARMR) for s in (1, -1)}
HAND = {s: emp(N + ("LeftHand_PIV" if s > 0 else "RightHand_PIV"), ARM[s], WR[s], C_HANDL if s > 0 else C_HANDR) for s in (1, -1)}

# ---------------------------------------------------------------------- boots
for s in (1, -1):
    side = "L" if s > 0 else "R"
    cx = s * 0.36
    n = N + f"Boot_{side}_"
    sole = [(cx - 0.21, 0.3), (cx + 0.21, 0.3), (cx + 0.23, -0.72), (cx + 0.14, -1.0), (cx - 0.14, -1.0), (cx - 0.23, -0.72)]
    upper = [(cx - 0.19, 0.27), (cx + 0.19, 0.27), (cx + 0.2, -0.7), (cx + 0.12, -0.93), (cx - 0.12, -0.93), (cx - 0.2, -0.7)]
    P(n + "Sole", prism(sole, "Z", 0.0, 0.08), "leather_dark", ROOT, C_BOOTS, 0.025)
    P(n + "Upper", prism(upper, "Z", 0.07, 0.46), "leather", ROOT, C_BOOTS, 0.05)
    P(n + "ToeCurl", hexa((cx - 0.13, cx + 0.13, -1.0, -0.78, 0.07), (cx - 0.07, cx + 0.07, -1.1, -0.99, 0.3)), "leather", ROOT, C_BOOTS, 0.03)
    P(n + "ToeTip", hexa((cx - 0.075, cx + 0.075, -1.115, -1.0, 0.27), (cx - 0.05, cx + 0.05, -1.12, -1.04, 0.36)), "gold", ROOT, C_BOOTS, 0.015, detail=True)
    welt = [(cx - 0.235, -0.6, 0.095), (cx - 0.215, -0.76, 0.095), (cx - 0.145, -1.01, 0.095), (cx + 0.145, -1.01, 0.095), (cx + 0.215, -0.76, 0.095), (cx + 0.235, -0.6, 0.095)]
    P(n + "GoldWelt", rect_sweep(welt, 0.022, 0.018, (0, 0, 1)), "gold", ROOT, C_BOOTS, 0.0, detail=True)

# ----------------------------------------------------------------- lower robe
P(N + "Robe_Skirt", hexa((-0.84, 0.84, -0.58, 0.56, 0.4), (-0.66, 0.66, -0.4, 0.42, 1.98)), "robe", ROOT, C_ROBE, 0.06)
P(N + "Robe_Hem", hexa((-0.9, 0.9, -0.64, 0.62, 0.16), (-0.87, 0.87, -0.61, 0.59, 0.47)), "emb_robe", ROOT, C_ROBE, 0.035,
  uv=("band", (0, 0, 1), 0.31))
# the left front panel overlaps the right one; its edge carries a gold strip
P(N + "Robe_FrontPanel", hexa((-0.1, 0.8, -0.62, -0.54, 0.42), (0.02, 0.62, -0.45, -0.38, 1.9)), "robe", ROOT, C_ROBE, 0.03)
P(N + "Robe_PanelEdge", limb(Vector((-0.08, -0.625, 0.47)), Vector((0.03, -0.455, 1.86)), (0.045, 0.025), (0.045, 0.025)), "gold", ROOT, C_ROBE, 0.012, detail=True)
P(N + "Robe_HemTopEdge", hexa((-0.885, 0.885, -0.625, 0.605, 0.455), (-0.88, 0.88, -0.62, 0.6, 0.5)), "gold_dark", ROOT, C_ROBE, 0.012, detail=True)

# ---------------------------------------------------------------------- torso
P(N + "Torso_RobeUpper", hexa((-0.66, 0.66, -0.4, 0.42, 1.9), (-0.6, 0.6, -0.36, 0.4, 3.9)), "robe", BODY, C_TORSO, 0.06)
P(N + "Torso_ShoulderSlope", hexa((-0.64, 0.64, -0.36, 0.4, 3.75), (-0.4, 0.4, -0.28, 0.34, 4.05)), "robe", BODY, C_TORSO, 0.06)
P(N + "Torso_Tunic", prism([(-0.06, 2.88), (0.06, 2.88), (0.3, 3.68), (-0.3, 3.68)], "Y", -0.42, -0.33), "shadow", BODY, C_TORSO, 0.02)
P(N + "Torso_FrontEdge", limb(Vector((0.02, -0.405, 2.08)), Vector((0.02, -0.4, 2.94)), (0.035, 0.025), (0.035, 0.025)), "gold", BODY, C_TORSO, 0.01, detail=True)
for s in (1, -1):
    side = "L" if s > 0 else "R"
    it, ib = Vector((s * 0.36, 0, 3.86)), Vector((-s * 0.03, 0, 2.95))    # inner edge, top and bottom
    ot, ob = Vector((s * 0.66, 0, 3.74)), Vector((s * 0.18, 0, 2.86))      # outer edge
    yfr = -0.51 if s > 0 else -0.49                                         # the left lapel lies over the right
    quad = [(ib.x, ib.z), (ob.x, ob.z), (ot.x, ot.z), (it.x, it.z)]
    P(N + f"Torso_Lapel_{side}", prism(quad, "Y", yfr, -0.36), "emb_secondary", BODY, C_TORSO, 0.025,
      uv=("fit", tuple(it), tuple(ib), tuple(ot), tuple(ob), 0.3))
    L = (it - ib).normalized()
    o = Vector((s * L.z, 0, -s * L.x))
    P(N + f"Torso_LapelTrim_{side}", limb(it + o * 0.03 + Vector((0, yfr - 0.012, 0)), ib + o * 0.03 + Vector((0, yfr - 0.012, 0)), (0.035, 0.022), (0.035, 0.022)),
      "gold", BODY, C_TORSO, 0.01, detail=True)


# ------------------------------------------------------------------ emblem
# the clasp where the lapels meet: two crossed diamonds, a turquoise gem, thin lines, a hanging pendant
EZ, EY = 3.09, -0.51


def diamond(cx, cz, rx, rz):
    return [(cx, cz - rz), (cx + rx, cz), (cx, cz + rz), (cx - rx, cz)]


for i, cx in enumerate((-0.13, 0.13)):
    P(N + f"Emblem_Diamond_{i + 1}", ring_prism(diamond(cx, EZ, 0.2, 0.25), diamond(cx, EZ, 0.125, 0.165), "Y", EY - 0.065 - 0.005 * i, EY + 0.02),
      "gold_pale", BODY, C_ACC, 0.012)
P(N + "Emblem_Gem", gem((0, EY - 0.075, EZ), 0.09, 0.055), "turquoise", BODY, C_ACC, 0.0)
for s in (1, -1):
    side = "L" if s > 0 else "R"
    P(N + f"Emblem_Line_{side}", box(min(s * 0.32, s * 0.47), max(s * 0.32, s * 0.47), EY - 0.03, EY + 0.012, EZ - 0.018, EZ + 0.018), "gold", BODY, C_ACC, 0.008, detail=True)
P(N + "Emblem_Chain", limb(Vector((0, EY - 0.02, EZ - 0.1)), Vector((0, -0.43, 2.48)), (0.018, 0.018), (0.018, 0.018)), "gold", BODY, C_ACC, 0.006)
P(N + "Emblem_Pendant", prism([(0, 2.24), (0.11, 2.37), (0, 2.5), (-0.11, 2.37)], "Y", -0.48, -0.41), "gold_pale", BODY, C_ACC, 0.012)
P(N + "Emblem_PendantGem", gem((0, -0.495, 2.37), 0.045, 0.03, sides=6), "turquoise", BODY, C_ACC, 0.0, detail=True)

# ----------------------------------------------------------------------- belt
P(N + "Belt_Band", box(-0.7, 0.7, -0.445, 0.475, 1.86, 2.12), "leather", BODY, C_BELT, 0.025)
P(N + "Belt_Buckle", ring_prism([(-0.15, 1.85), (0.15, 1.85), (0.15, 2.13), (-0.15, 2.13)], [(-0.08, 1.92), (0.08, 1.92), (0.08, 2.06), (-0.08, 2.06)], "Y", -0.505, -0.43),
  "gold_pale", BODY, C_BELT, 0.012)
P(N + "Belt_BucklePin", box(-0.02, 0.02, -0.49, -0.44, 1.92, 2.06), "gold_dark", BODY, C_BELT, 0.0, detail=True)
P(N + "Belt_Pouch", hexa((-0.68, -0.32, -0.67, -0.45, 1.44), (-0.66, -0.34, -0.65, -0.45, 1.87)), "leather", BODY, C_BELT, 0.05)
P(N + "Belt_PouchFlap", hexa((-0.695, -0.305, -0.7, -0.53, 1.66), (-0.69, -0.31, -0.675, -0.49, 1.9)), "leather_dark", BODY, C_BELT, 0.03)
P(N + "Belt_PouchClasp", gem((-0.5, -0.705, 1.7), 0.05, 0.03, sides=6), "turquoise", BODY, C_BELT, 0.0)


def octo(cx, cz, r):
    return [(cx + r * math.cos(D(22.5 + 45 * k)), cz + r * math.sin(D(22.5 + 45 * k))) for k in range(8)]


for i, (cx, cz) in enumerate(((-0.24, 1.66), (-0.15, 1.58))):
    P(N + f"Belt_CoinLink_{i + 1}", box(cx - 0.012, cx + 0.012, -0.485 - 0.02 * i, -0.445, cz + 0.06, 1.88), "gold_dark", BODY, C_BELT, 0.0, detail=True)
    P(N + f"Belt_Coin_{i + 1}", prism(octo(cx, cz, 0.075), "Y", -0.51 - 0.02 * i, -0.47 - 0.02 * i), "gold_pale", BODY, C_BELT, 0.012)

# ----------------------------------------------------------------- sleeves
OCT = 1.0 / math.cos(math.pi / 8)   # octagon circumradius for a given flat distance
BELL_AM, BELL_KS, BELL_TH, BELL_C = 0.88, 0.42, 0.05, 0.08     # mouth position along the forearm, slant, fabric thickness, lift
BELL_MOUTH = (0.23, 0.33, 0.27, 0.27, 0.07, 0.08)             # top/bottom half widths, height above/below, chamfers
BAND_H, HEM_W = 0.17, 0.05


def bell_frame(s):
    E, Wr = EL[s], WR[s]
    A = (Wr - E).normalized()
    Z = Vector((0, 0, 1))
    U = (Z - A * Z.dot(A)).normalized()
    B = A.cross(U).normalized()
    if B.x * s < 0:
        B = -B
    return E, A, B, U


def bell_loop(frame, a, sec, c, slant, grow=0.0):
    """World loop of a sleeve section: centred on the forearm axis lifted by c; a slanted mouth sits at a + slant*u."""
    E, A, B, U = frame
    pts = trapezoid(*sec)
    out = []
    for (pb, pu) in pts:
        d = Vector((pb, pu))
        n = d.normalized() if d.length > 1e-6 else Vector((0, 1))
        pb2, pu2 = pb + n.x * grow, pu + n.y * grow
        out.append(E + A * (a + slant * pu) + B * pb2 + U * (c + pu2))
    return out


def shrink_sec(sec, t):
    wt, wb, ht, hb, ct, cb = sec
    return (wt - t, wb - t, ht - t, hb - t, max(ct - t * 0.4, 0.02), max(cb - t * 0.4, 0.02))


def band_uv_fn(frame):
    """Embroidery tile wrapped around the slanted band: u along the outline, v from the elbow side to the hem."""
    E, A, B, U = frame
    loop = [Vector(p) for p in trapezoid(*BELL_MOUTH)]
    seg = [(loop[i], loop[(i + 1) % len(loop)]) for i in range(len(loop))]
    cum = [0.0]
    for p, q in seg:
        cum.append(cum[-1] + (q - p).length)
    a0 = BELL_AM - HEM_W - BAND_H

    def fn(co, nrm):
        if abs(Vector(nrm).dot(A)) > 0.55:
            return None
        rel = Vector(co) - (E + U * BELL_C)
        q = Vector((rel.dot(B), rel.dot(U)))
        best = None
        for i, (p, r) in enumerate(seg):
            d = r - p
            t = max(0.0, min(1.0, (q - p).dot(d) / d.length_squared))
            dist = (p + d * t - q).length
            if best is None or dist < best[0]:
                best = (dist, cum[i] + t * d.length, (p + d * t).y)
        _, sp, un = best
        return (sp / BAND_H, (rel.dot(A) - BELL_KS * un - a0) / BAND_H)
    return fn, cum[-1] / BAND_H


for s in (1, -1):
    side = "L" if s > 0 else "R"
    C_A = C_ARML if s > 0 else C_ARMR
    n = N + f"Arm_{side}_"
    Sh, E, Wr = SH[s], EL[s], WR[s]
    d1 = (E - Sh).normalized()
    d2 = (Wr - E).normalized()
    # upper sleeve: octagonal and tapered, its top tucked under the pelerine
    P(n + "SleeveUpper", sweep([Sh + d1 * 0.15, E + d1 * 0.1], [(0.15 * OCT, 0.17 * OCT), (0.2 * OCT, 0.22 * OCT)], 8, (0, 1, 0), math.pi / 8),
      "robe", ARM[s], C_A, 0.03)
    P(n + "SleeveElbow", sweep([E - d1 * 0.1, E + d2 * 0.12], [(0.21 * OCT, 0.23 * OCT), (0.21 * OCT, 0.23 * OCT)], 8, (0, 1, 0), math.pi / 8),
      "robe", ARM[s], C_A, 0.03)
    # forearm bell: closed cup = outer wall flaring to a slanted trapezoid mouth, a lip, and an inner wall in shadow
    fr = bell_frame(s)
    inner = shrink_sec(BELL_MOUTH, BELL_TH)
    rings = [bell_loop(fr, -0.06, (0.2, 0.2, 0.21, 0.21, 0.06, 0.06), 0.0, 0.0),
             bell_loop(fr, 0.36, (0.21, 0.23, 0.22, 0.22, 0.06, 0.07), 0.03, 0.0),
             bell_loop(fr, BELL_AM - HEM_W - BAND_H - 0.04, BELL_MOUTH, BELL_C, BELL_KS),
             bell_loop(fr, BELL_AM, BELL_MOUTH, BELL_C, BELL_KS),
             bell_loop(fr, BELL_AM, inner, BELL_C, BELL_KS),
             bell_loop(fr, BELL_AM - 0.3, inner, BELL_C, BELL_KS)]
    bell = P(n + "SleeveFore", ring_tube(rings), "robe", ARM[s], C_A, 0.02)
    bell.data.materials.append(M("shadow"))
    _, A_, B_, U_ = fr
    wc = world_center(bell)
    for poly in bell.data.polygons:
        cw = poly.center + wc
        rel = cw - (E + U_ * BELL_C)
        radial = (B_ * rel.dot(B_) + U_ * rel.dot(U_))
        nn = poly.normal
        a_here = rel.dot(A_) - BELL_KS * rel.dot(U_)
        if (radial.length > 1e-6 and nn.dot(radial.normalized()) < -0.3 and a_here > BELL_AM - 0.4) or \
           (nn.dot(A_) > 0.5 and a_here < BELL_AM - 0.2):
            poly.material_index = 1
    # embroidered band just behind the hem, slightly proud of the sleeve
    band = [bell_loop(fr, BELL_AM - HEM_W - BAND_H, BELL_MOUTH, BELL_C, BELL_KS, 0.012),
            bell_loop(fr, BELL_AM - HEM_W + 0.005, BELL_MOUTH, BELL_C, BELL_KS, 0.012),
            bell_loop(fr, BELL_AM - HEM_W + 0.005, BELL_MOUTH, BELL_C, BELL_KS, -0.03),
            bell_loop(fr, BELL_AM - HEM_W - BAND_H, BELL_MOUTH, BELL_C, BELL_KS, -0.03)]
    ufn, period = band_uv_fn(fr)
    P(n + "Cuff", ring_tube(band, cyclic=True), "emb_robe", ARM[s], C_A, 0.0, uv=("fn", ufn, period))
    # gold hem wrapped over the lip of the mouth (outer face, lip and a little of the inside)
    hem = [bell_loop(fr, BELL_AM - HEM_W, BELL_MOUTH, BELL_C, BELL_KS, 0.02),
           bell_loop(fr, BELL_AM + 0.018, BELL_MOUTH, BELL_C, BELL_KS, 0.02),
           bell_loop(fr, BELL_AM + 0.018, inner, BELL_C, BELL_KS, -0.018),
           bell_loop(fr, BELL_AM - HEM_W, inner, BELL_C, BELL_KS, -0.018)]
    P(n + "CuffEdge", ring_tube(hem, cyclic=True), "gold", ARM[s], C_A, 0.008)

# ------------------------------------------------------------------- hands
for s in (1, -1):
    side = "L" if s > 0 else "R"
    C_H = C_HANDL if s > 0 else C_HANDR
    n = N + f"Hand_{side}_"
    Wr = WR[s]
    dh = Vector((-s * 0.05, -0.8, -0.6)).normalized()    # wrist bent a little forward of the hanging forearm
    Z = Vector((0, 0, 1))
    side_v = Z.cross(dh).normalized()                    # across the back of the hand
    if side_v.x * s < 0:
        side_v = -side_v                                 # points outward
    up = dh.cross(side_v).normalized()
    if up.z < 0:
        up = -up
    P(n + "GloveCuff", rect_sweep([Wr - dh * 0.22, Wr + dh * 0.14], 0.18, 0.15, up), "glove", HAND[s], C_H, 0.035)
    P(n + "Bracelet", rect_sweep([Wr + dh * 0.1, Wr + dh * 0.14], 0.2, 0.172, up), "leather_dark", HAND[s], C_H, 0.01)
    p0 = Wr + dh * 0.14
    p1 = Wr + dh * 0.45
    P(n + "Palm", rect_sweep([p0, p1], 0.2, 0.12, up), "glove", HAND[s], C_H, 0.04)
    for k, off in enumerate((-0.146, -0.049, 0.049, 0.146)):
        f0 = p1 + side_v * off - dh * 0.02 + up * 0.01
        f1 = f0 + dh * 0.15 - up * 0.07
        f2 = f1 + dh * 0.05 - up * 0.08
        P(n + f"Finger_{k + 1}", rect_sweep([f0, f1, f2], 0.043, 0.058, up), "glove", HAND[s], C_H, 0.018)
    t0 = Wr + dh * 0.22 - side_v * 0.18
    t1 = t0 + dh * 0.17 - side_v * 0.07 - up * 0.04
    P(n + "Thumb", rect_sweep([t0, t1], 0.052, 0.058, up), "glove", HAND[s], C_H, 0.02)

# ----------------------------------------------------------------------- hood
# (the shoulder capelet is lofted with the same rounded rings as the hood, so it is defined after them)
Y0, KT, ZP = -0.56, 0.12, 4.0


def Yo(z):
    """The hood opening lies on a plane tilted slightly back."""
    return Y0 + KT * (z - ZP)


NRM = Vector((0, -1, KT)).normalized()   # opening plane normal, toward the viewer
# (z, half width, front y, back y, front chamfer, back chamfer): drapes over the shoulders,
# tapers to a soft point, the crown pulled back past the nape
HOOD_RINGS = [
    (3.95, 0.6, Yo(3.95), 0.6, 0.1, 0.22),
    (4.07, 0.63, Yo(4.07), 0.66, 0.11, 0.25),
    (4.28, 0.65, Yo(4.28), 0.7, 0.12, 0.27),
    (4.53, 0.63, Yo(4.53), 0.71, 0.12, 0.27),
    (4.78, 0.57, Yo(4.78), 0.71, 0.12, 0.25),
    (5.0, 0.49, Yo(5.0), 0.7, 0.11, 0.22),
    (5.18, 0.39, Yo(5.18), 0.69, 0.1, 0.18),
    (5.26, 0.31, Yo(5.26), 0.69, 0.09, 0.15),
    (5.36, 0.22, -0.27, 0.7, 0.075, 0.12),
    (5.43, 0.14, 0.0, 0.72, 0.05, 0.08),
    (5.48, 0.075, 0.27, 0.74, 0.03, 0.045),
    (5.5, 0.027, 0.55, 0.75, 0.011, 0.015),
]


HOOD_BULGE = 0.035


def ring_pts(w, yf, yb, cf, cb):
    """Chamfered rectangle whose sides swell a little behind the opening, like cloth filled by the head."""
    cf, cb = min(cf, w * 0.9), min(cb, w * 0.9)
    k = min(1.0, (yb - yf) * 0.95 / (cf + cb))
    cf, cb = cf * k, cb * k
    ym = yf + cf + (yb - cb - yf - cf) * 0.45
    bw = w + HOOD_BULGE * min(1.0, w / 0.6)
    return [(w - cf, yf), (w, yf + cf), (bw, ym), (w, yb - cb), (w - cb, yb),
            (-(w - cb), yb), (-w, yb - cb), (-bw, ym), (-w, yf + cf), (-(w - cf), yf)]


def hood_side_x(z, y):
    """Outer x of the hood's side surface at height z and depth y."""
    w, yf, yb, cf, cb = hood_ring_at(z)
    pts = ring_pts(w, yf, yb, cf, cb)[1:4]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if y0 <= y <= y1:
            return x0 + (x1 - x0) * (y - y0) / (y1 - y0)
    return w


def hood_loft(rings, bulge=True):
    K = 10
    v, f = [], []
    for (z, w, yf, yb, cf, cb) in rings:
        pts = ring_pts(w, yf, yb, cf, cb)
        if not bulge:
            pts[2] = (w, pts[2][1])
            pts[7] = (-w, pts[7][1])
        v += [(x, y, z) for x, y in pts]
    n = len(rings)
    for r in range(n - 1):
        for k in range(K):
            a, b = r * K + k, r * K + (k + 1) % K
            f.append((a, b, b + K, a + K))
    f.append(tuple(reversed(range(K))))
    f.append(tuple(range((n - 1) * K, n * K)))
    return v, f


def hood_ring_at(z):
    for (za, *ra), (zb, *rb) in zip(HOOD_RINGS, HOOD_RINGS[1:]):
        if za <= z <= zb:
            t = (z - za) / (zb - za)
            return [a + (b - a) * t for a, b in zip(ra, rb)]
    return list(HOOD_RINGS[0][1:]) if z < HOOD_RINGS[0][0] else list(HOOD_RINGS[-1][1:])


# arch of the opening: short vertical sides, a softened pointed top
AW, ZS, ZB, APEX = 0.36, 4.32, 3.9, 5.06
AR = (AW * AW + (APEX - ZS) ** 2) / (2 * AW)


def arch_outline(per_arc=8):
    amax = math.acos((AR - AW) / AR)
    right = [(AW, ZB), (AW, (ZB + ZS) / 2)]
    for k in range(per_arc + 1):
        a = amax * k / per_arc
        right.append((AW - AR + AR * math.cos(a), ZS + AR * math.sin(a)))
    left = [(-x, z) for x, z in reversed(right[:-1])]
    pts = right + left
    # one Chaikin pass softens the apex; the two ends stay where they are
    sm = [pts[0]]
    for i in range(len(pts) - 1):
        (x0, z0), (x1, z1) = pts[i], pts[i + 1]
        sm += [(0.75 * x0 + 0.25 * x1, 0.75 * z0 + 0.25 * z1), (0.25 * x0 + 0.75 * x1, 0.25 * z0 + 0.75 * z1)]
    sm.append(pts[-1])
    return sm


ARCH = arch_outline()


def arch_path(offset, depth):
    """3D path along the opening: `offset` in-plane outward from the cut edge, `depth` toward the viewer."""
    out = []
    n = len(ARCH)
    for i, (x, z) in enumerate(ARCH):
        xa, za = ARCH[max(i - 1, 0)]
        xb, zb = ARCH[min(i + 1, n - 1)]
        tx, tz = xb - xa, zb - za
        ln = math.hypot(tx, tz)
        ox, oz = tz / ln, -tx / ln        # perpendicular in the X-Z plane
        if ox * x + oz * (z - 4.4) < 0:
            ox, oz = -ox, -oz             # outward, away from the face
        px, pz = x + ox * offset, z + oz * offset
        out.append(Vector((px, Yo(pz), pz)) + NRM * depth)
    return out


hood = P(N + "Hood_Shell", hood_loft(HOOD_RINGS), "robe", HEAD, C_HOOD, 0.05)
# carve the face cavity with an arch-shaped prism (its faces take the shadow material)
cut_poly = [(AW, 3.3)] + [(x, z) for x, z in ARCH] + [(-AW, 3.3)]
cme, cbm = build_mesh("CUT_HoodOpening", prism(cut_poly, "Y", -2.5, 0.24), 0, 1)
cbm.to_mesh(cme)
cbm.free()
cutter = bpy.data.objects.new("CUT_HoodOpening", cme)
scene.collection.objects.link(cutter)
cme.materials.append(M("face"))
cutter.location = Vector((0, 0, 0))   # built in world coordinates
bpy.context.view_layer.update()
mod = hood.modifiers.new("Opening", "BOOLEAN")
mod.operation = "DIFFERENCE"
mod.solver = "EXACT"
mod.material_mode = "TRANSFER"
mod.object = cutter
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
new_me = bpy.data.meshes.new_from_object(hood.evaluated_get(dg))
hood.modifiers.remove(mod)
old = hood.data
hood.data = new_me
new_me.name = N + "Hood_Shell"
bpy.data.meshes.remove(old)
bpy.data.objects.remove(cutter)
bpy.data.meshes.remove(cme)
reuv(hood)

# thick fabric rim, a broad gold trim on it and a thin inner trim
P(N + "Hood_Rim", rect_sweep(arch_path(0.04, 0.02), 0.1, 0.038, NRM), "robe", HEAD, C_HOOD, 0.025)
P(N + "Hood_TrimOuter", rect_sweep(arch_path(0.08, 0.075), 0.05, 0.018, NRM), "gold", HEAD, C_HOOD, 0.012)
P(N + "Hood_TrimInner", rect_sweep(arch_path(-0.03, 0.08), 0.016, 0.014, NRM), "gold_pale", HEAD, C_HOOD, 0.0, detail=True)


# layered folds where the hood gathers under the chin
def cowl(pts, dy):
    return [Vector((x, Yo(z) + dy, z)) for x, z in pts]


P(N + "Hood_Cowl_Upper", rect_sweep(cowl([(-0.5, 4.08), (-0.23, 3.89), (0, 3.81), (0.23, 3.89), (0.5, 4.08)], 0.03), 0.08, 0.07, NRM),
  "secondary", HEAD, C_HOOD, 0.03)
P(N + "Hood_Cowl_Lower", rect_sweep(cowl([(-0.6, 3.98), (-0.3, 3.76), (0, 3.69), (0.3, 3.76), (0.6, 3.98)], -0.035), 0.075, 0.07, NRM),
  "secondary", HEAD, C_HOOD, 0.03)
# seam down the back of the hood
P(N + "Hood_BackSeam", rect_sweep([(0, hood_ring_at(z)[2], z) for z in (5.48, 5.37, 5.15, 4.8, 4.37, 4.07)], 0.03, 0.035, (1, 0, 0)),
  "secondary", HEAD, C_HOOD, 0.01, detail=True)

# layered shoulder capelet under the hood drape (front kept behind the lapels and the tunic)
CAPE_W, CAPE_DROP = 0.98, 0.12   # the hem hangs lower over the arms than at the chest and back


def cape_z(x, z0):
    return z0 - CAPE_DROP * (x / CAPE_W) ** 2


_cv, _cf = hood_loft([(3.4, CAPE_W, -0.44, 0.5, 0.1, 0.3), (3.8, 0.88, -0.38, 0.48, 0.1, 0.28), (4.05, 0.5, -0.28, 0.44, 0.08, 0.2)], False)
_cv = [(x, y, cape_z(x, z) if abs(z - 3.4) < 1e-6 else z) for x, y, z in _cv]
P(N + "Torso_Capelet", (_cv, _cf), "secondary", BODY, C_TORSO, 0.05)
_cp = ring_pts(CAPE_W + 0.012, -0.452, 0.512, 0.1, 0.3)
_hem = [(0.6, -0.452)] + [_cp[i] for i in (0, 1, 3, 4, 5, 6, 8, 9)] + [(-0.6, -0.452)]
P(N + "Torso_CapeletEdge", rect_sweep([(x, y, cape_z(x, 3.43)) for x, y in _hem], 0.026, 0.03, (0, 0, 1)), "gold", BODY, C_TORSO, 0.01, detail=True)
# the hood ends in a short pointed tail down the upper back
def tail_prism(poly, y0, yb_fn):
    """Polygon (x, z) whose back face leans: thick where it leaves the hood, thin at its point."""
    n = len(poly)
    v = [(x, y0, z) for x, z in poly] + [(x, yb_fn(z), z) for x, z in poly]
    f = [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return v, f


def tail_back(z):
    return 0.55 + 0.06 * (z - 3.2) / 0.85


P(N + "Hood_BackTail", tail_prism([(-0.55, 4.05), (0.55, 4.05), (0.44, 3.45), (0, 3.2), (-0.44, 3.45)], 0.37, tail_back), "robe", HEAD, C_HOOD, 0.04)
P(N + "Hood_BackTailTip", prism([(0, 3.2), (0.075, 3.28), (0, 3.36), (-0.075, 3.28)], "Y", tail_back(3.28) - 0.02, tail_back(3.28) + 0.022), "gold", HEAD, C_HOOD, 0.01, detail=True)

# ----------------------------------------------------------------------- face
P(N + "Face_Head", box(-0.44, 0.44, -0.34, 0.22, 3.85, 5.15), "face", HEAD, C_FACE, 0.08, 1)   # fills the arch: only a black void shows
P(N + "Face_Neck", box(-0.22, 0.22, -0.24, 0.14, 3.7, 4.0), "face", HEAD, C_FACE, 0.04)

# ----------------------------------------------------------------------- eyes
EYE_Z = 4.6
EYE = [(0.055, EYE_Z - 0.025), (0.1, EYE_Z + 0.01), (0.23, EYE_Z + 0.045), (0.27, EYE_Z + 0.04),
       (0.24, EYE_Z + 0.004), (0.108, EYE_Z - 0.032)]


def shrink(poly, fx, fz):
    cx = sum(p[0] for p in poly) / len(poly)
    cz = sum(p[1] for p in poly) / len(poly)
    return [(cx + (x - cx) * fx, cz + (z - cz) * fz) for x, z in poly]


for s in (1, -1):
    side = "L" if s > 0 else "R"
    poly = [(s * x, z) for x, z in EYE]
    if s < 0:
        poly = list(reversed(poly))
    P(N + f"Eye_{side}_Edge", prism(poly, "Y", -0.37, -0.32), "eye_edge", HEAD, C_EYES, 0.0)
    P(N + f"Eye_{side}_Core", prism(shrink(poly, 0.78, 0.5), "Y", -0.385, -0.36), "eye", HEAD, C_EYES, 0.0, detail=True)

# ----------------------------------------------------------- presentation set
def pres_mesh(name, vf, mat, bevel=0.03):
    me, bm = build_mesh(name, vf, bevel, 1)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    C_PRES.objects.link(ob)
    me.materials.append(MATS[mat])
    return ob


def octagon(r, rot=22.5):
    return [(r * math.cos(D(rot + 45 * i)), r * math.sin(D(rot + 45 * i))) for i in range(8)]


R_PL = 2.35
PLINTH = [pres_mesh("Plinth_Base", prism(octagon(R_PL), "Z", -0.42, -0.09), "sand", 0.04),
          pres_mesh("Plinth_GoldBorder", prism(octagon(R_PL + 0.035), "Z", -0.09, -0.045), "plinth_gold", 0.012),
          pres_mesh("Plinth_Top", prism(octagon(R_PL - 0.03), "Z", -0.05, 0.0), "sand_top", 0.02),
          pres_mesh("Plinth_TurquoiseRing", ring_prism(octagon(2.12), octagon(2.04), "Z", -0.01, 0.006), "plinth_turq", 0.0)]
apo = R_PL * math.cos(D(22.5))
for k in range(8):
    ang = D(45 * k)
    c = Vector((math.cos(ang), math.sin(ang), 0))
    t = Vector((-math.sin(ang), math.cos(ang), 0))
    q = [c * (apo + 0.01) + Vector((0, 0, -0.255)) + t * 0.11, c * (apo + 0.01) + Vector((0, 0, -0.32)),
         c * (apo + 0.01) + Vector((0, 0, -0.255)) - t * 0.11, c * (apo + 0.01) + Vector((0, 0, -0.19))]
    v = [tuple(p) for p in q] + [tuple(p - c * 0.03) for p in q]
    f = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    PLINTH.append(pres_mesh(f"Plinth_Inlay_{k + 1}", (v, f), "plinth_turq", 0.0))

AV_X = -4.7
AV = [("Legs", (-0.98, 0.98, -0.5, 0.5, 0, 2)), ("Torso", (-1, 1, -0.5, 0.5, 2, 4)), ("ArmL", (1.02, 2, -0.5, 0.5, 2, 4)),
      ("ArmR", (-2, -1.02, -0.5, 0.5, 2, 4)), ("Head", (-0.6, 0.6, -0.6, 0.6, 4, 5))]
AVATAR = []
for nm, b in AV:
    AVATAR.append(pres_mesh("ScaleAvatar_5stud_" + nm, box(*b), "avatar", 0.04))
AVATAR.append(pres_mesh("ScaleAvatar_Pad", prism(octagon(2.25), "Z", -0.42, 0.0), "sand", 0.04))


def place_avatar(loc):
    for o in AVATAR:
        o.location = loc


place_avatar((AV_X, 0, 0))


def aim(az, el):
    return Vector((-math.sin(D(az)) * math.cos(D(el)), -math.cos(D(az)) * math.cos(D(el)), math.sin(D(el))))


def light(name, kind, az, el, energy, color, angle=None):
    ld = bpy.data.lights.new(name, kind)
    ld.energy = energy
    ld.color = color
    if angle is not None:
        ld.angle = D(angle)
    ob = bpy.data.objects.new(name, ld)
    C_PRES.objects.link(ob)
    d = aim(az, el)
    ob.location = d * 30 + Vector((0, 0, 3))
    ob.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return ob


KEY = light("Key_UpperLeft", "SUN", 32, 48, 3.4, (1.0, 0.93, 0.82), 25)
FILL = light("Fill_Soft", "SUN", -62, 12, 0.9, (0.8, 0.82, 1.0), 45)
RIM = light("Rim_Hood", "SUN", 168, 38, 3.2, (1.0, 0.82, 0.62), 10)
gl = bpy.data.lights.new("Hood_EyeGlow", "POINT")
gl.energy = 0.0 if BLOCKOUT else 1.6
gl.color = (1.0, 0.72, 0.3)
gl.shadow_soft_size = 0.08
GLOW = bpy.data.objects.new("Hood_EyeGlow", gl)
C_PRES.objects.link(GLOW)
GLOW.location = (0, -0.48, EYE_Z + 0.02)

world = bpy.data.worlds.new("Dusk_Plum_Backdrop")
if not world.node_tree:
    world.use_nodes = True
scene.world = world
wn = world.node_tree
wn.nodes.clear()
lp = wn.nodes.new("ShaderNodeLightPath")
bg_cam = wn.nodes.new("ShaderNodeBackground")
BG = lin(hex_srgb("#3F3350")) + [1]
bg_cam.inputs[0].default_value = BG
bg_amb = wn.nodes.new("ShaderNodeBackground")
bg_amb.inputs[0].default_value = (0.42, 0.38, 0.46, 1)
bg_amb.inputs[1].default_value = 0.7
mix = wn.nodes.new("ShaderNodeMixShader")
wo = wn.nodes.new("ShaderNodeOutputWorld")
wn.links.new(lp.outputs["Is Camera Ray"], mix.inputs[0])
wn.links.new(bg_amb.outputs[0], mix.inputs[1])
wn.links.new(bg_cam.outputs[0], mix.inputs[2])
wn.links.new(mix.outputs[0], wo.inputs[0])


def camera(name, target, az, el, cover, lens=None):
    cd = bpy.data.cameras.new(name)
    ob = bpy.data.objects.new(name, cd)
    C_PRES.objects.link(ob)
    t = Vector(target)
    d = aim(az, el)
    if lens:
        cd.lens = lens
        cd.sensor_fit = "VERTICAL"
        cd.sensor_height = 36
        dist = (cover / 2) / (18 / lens)
    else:
        cd.type = "ORTHO"
        cd.ortho_scale = cover
        dist = 40
    cd.clip_end = 500
    ob.location = t + d * dist
    ob.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    return ob


HERO_AZ = -34
CAM_FRONT = camera("CAM_Front", (0, 0, 2.55), 0, 0, 6.6)
CAM_TQ = camera("CAM_ThreeQuarter", (0.05, 0, 2.55), HERO_AZ, 12, 6.9)
CAM_BACK = camera("CAM_Back", (0, 0, 2.55), 158, 12, 6.9)
CAM_SIDE = camera("CAM_Side", (0, 0, 2.55), -90, 0, 6.6)
CAM_CLOSE = camera("CAM_CloseUp", (0.0, -0.4, 4.2), -22, 6, 2.7)
CAM_SCALE = camera("CAM_ScaleComparison", (-2.2, 0, 2.45), -16, 6, 10.6)
CAM_SCALE_SIDE = camera("CAM_Scale_Side", (-2.2, 0, 2.45), -90, 0, 10.6)
CAM_GAME = camera("CAM_Gameplay", (0, 0, 2.4), -20, 24, 14.0, 26)   # ~70 deg FOV from ~14 studs, like the default player camera

# ------------------------------------------------------------------- measures
bpy.context.view_layer.update()


def bounds(objs):
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    for o in objs:
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            for i in range(3):
                lo[i] = min(lo[i], w[i])
                hi[i] = max(hi[i], w[i])
    return lo, hi


def named(*frag):
    return [o for o in PARTS if any(f in o.name for f in frag)]


lo, hi = bounds(PARTS)
hlo, hhi = bounds(named("Hood_Shell"))
mlo, mhi = bounds(named("Torso_Capelet"))
report = {
    "stage": STAGE, "parts": len(PARTS),
    "tris": sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in PARTS),
    "min": [round(v, 4) for v in lo], "max": [round(v, 4) for v in hi],
    "height_soles_to_hood_tip": round(hi.z - lo.z, 4),
    "width_x": round(hi.x - lo.x, 4), "depth_y": round(hi.y - lo.y, 4),
    "hood_shell_width": round(hhi.x - hlo.x, 3), "hood_shell_depth": round(hhi.y - hlo.y, 3),
    "hood_height_above_shoulders": round(hhi.z - mhi.z, 3), "shoulder_line_z": round(mhi.z, 3),
    "hood_total_height": round(hhi.z - hlo.z, 3),
    "sole_L_min_z": round(bounds(named("Boot_L_Sole"))[0].z, 5),
    "sole_R_min_z": round(bounds(named("Boot_R_Sole"))[0].z, 5),
    "robe_hem_min_z": round(bounds(named("Robe_Hem"))[0].z, 4),
    "hand_tip_min_y": round(bounds(named("Finger_"))[0].y, 3),
    "eyes_z": EYE_Z,
}

# -------------------------------------------------------------------- renders
scene.render.engine = "BLENDER_EEVEE"
try:
    scene.eevee.taa_render_samples = 48
except Exception:
    pass
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.file_format = "PNG"
scene.render.film_transparent = False
scene.render.use_freestyle = True
scene.render.line_thickness_mode = "ABSOLUTE"
scene.render.line_thickness = 1.4
vl = bpy.context.view_layer
fs = vl.freestyle_settings
ls = fs.linesets[0] if len(fs.linesets) else fs.linesets.new("Contour")
ls.select_silhouette = True
ls.select_border = True
ls.select_crease = False
ls.select_external_contour = True
ls.select_by_collection = True
ls.collection = C_EYES
ls.collection_negation = "EXCLUSIVE"
if ls.linestyle is None:
    ls.linestyle = bpy.data.linestyles.new("Merchant_Contour")
ls.linestyle.color = (0.004, 0.0025, 0.006)
ls.linestyle.thickness = 1.4


def render(cam, path, w, h, avatar=False, thick=1.7):
    for o in AVATAR:
        o.hide_render = not avatar
    ls.linestyle.thickness = thick
    scene.camera = cam
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.resolution_percentage = 100
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


if BLOCKOUT:
    render(CAM_SCALE, os.path.join(REN, "blockout_threequarter_scale.png"), 1600, 1000, True)
    CAM_FRONT.data.ortho_scale = 10.6
    CAM_FRONT.location.x = -2.2
    render(CAM_FRONT, os.path.join(REN, "blockout_front_scale.png"), 1600, 1000, True)
    place_avatar((0, 4.6, 0))
    CAM_SCALE_SIDE.location.y = 2.3
    render(CAM_SCALE_SIDE, os.path.join(REN, "blockout_side_scale.png"), 1600, 1000, True)
    place_avatar((AV_X, 0, 0))
    render(CAM_TQ, os.path.join(REN, "blockout_threequarter.png"), 900, 1100)
    render(CAM_TQ, os.path.join(REN, "blockout_thumb.png"), 160, 160, thick=0.7)
    render(CAM_BACK, os.path.join(REN, "blockout_back.png"), 900, 1100)
    render(camera("CAM_Debug_LeftShoulder", (0.9, 0.2, 3.7), -120, 20, 2.6), os.path.join(REN, "blockout_debug_shoulder.png"), 800, 800)
else:
    render(CAM_FRONT, os.path.join(OUT, "Desert_Merchant_Front.png"), 1200, 1500)
    render(CAM_TQ, os.path.join(OUT, "Desert_Merchant_ThreeQuarter.png"), 1200, 1500)
    render(CAM_BACK, os.path.join(OUT, "Desert_Merchant_Back.png"), 1200, 1500)
    render(CAM_CLOSE, os.path.join(OUT, "Desert_Merchant_CloseUp.png"), 1200, 1200)
    render(CAM_SCALE, os.path.join(OUT, "Desert_Merchant_ScaleComparison.png"), 1600, 1000, True)
    render(CAM_SIDE, os.path.join(REN, "check_side.png"), 900, 1100)
    counter = pres_mesh("CHECK_Counter", box(-2.3, 2.3, -2.05, -1.12, 0.0, 2.17), "sand", 0.05)
    counter_top = pres_mesh("CHECK_CounterTop", box(-2.4, 2.4, -2.12, -1.05, 2.17, 2.3), "sand_top", 0.04)
    render(camera("CAM_Counter", (0, -0.6, 3.0), 0, 14, 16.0, 40), os.path.join(REN, "check_counter.png"), 960, 640, thick=1.0)
    for o in (counter, counter_top):
        o.hide_render = True
    render(camera("CAM_Hands", (0.0, -0.8, 2.15), -28, 25, 1.9), os.path.join(REN, "check_hands.png"), 900, 700)
    render(CAM_TQ, os.path.join(REN, "check_thumb_160.png"), 160, 160, thick=0.6)
    for o in PLINTH:
        o.hide_render = True
    render(CAM_GAME, os.path.join(REN, "check_gameplay_distance.png"), 960, 540, thick=0.8)
    # bright light: is the face still black and are the eyes still the brightest thing in the hood?
    KEY.data.energy, FILL.data.energy = 7.5, 2.5
    KEY.rotation_euler = (-aim(-10, 30)).to_track_quat("-Z", "Y").to_euler()
    bg_amb.inputs[1].default_value = 1.6
    render(CAM_GAME, os.path.join(REN, "check_gameplay_bright.png"), 960, 540, thick=0.8)
    render(CAM_CLOSE, os.path.join(REN, "check_closeup_bright.png"), 700, 700)
    KEY.data.energy, FILL.data.energy = 3.4, 0.9
    KEY.rotation_euler = aim(32, 48).to_track_quat("Z", "Y").to_euler()
    bg_amb.inputs[1].default_value = 0.7
    for o in PLINTH:
        o.hide_render = False
    # silhouette: solid black from the hero camera
    black = bpy.data.materials.new("CHECK_Black")
    if not black.node_tree:
        black.use_nodes = True
    black.node_tree.nodes.clear()
    em = black.node_tree.nodes.new("ShaderNodeEmission")
    em.inputs[0].default_value = (0, 0, 0, 1)
    mo = black.node_tree.nodes.new("ShaderNodeOutputMaterial")
    black.node_tree.links.new(em.outputs[0], mo.inputs[0])
    vl.material_override = black
    scene.render.use_freestyle = False
    bg_cam.inputs[0].default_value = (1, 1, 1, 1)
    for o in PLINTH:
        o.hide_render = True
    render(CAM_TQ, os.path.join(REN, "check_silhouette_tq.png"), 600, 750)
    render(CAM_FRONT, os.path.join(REN, "check_silhouette_front.png"), 600, 750)
    render(CAM_SIDE, os.path.join(REN, "check_silhouette_side.png"), 600, 750)
    vl.material_override = None
    bpy.data.materials.remove(black)
    scene.render.use_freestyle = True
    bg_cam.inputs[0].default_value = BG
    for o in PLINTH:
        o.hide_render = False
    for o in AVATAR:
        o.hide_render = True
    scene.camera = CAM_TQ
    scene.render.resolution_x, scene.render.resolution_y = 1200, 1500
    scene.render.filepath = "//renders/"
    for o in bpy.data.objects:
        o.select_set(False)
    for o in C_ROOT.all_objects:
        o.select_set(True)
    glb = os.path.join(OUT, "Desert_Merchant.glb")
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_cameras=False, export_lights=False)
    for o in bpy.data.objects:
        o.select_set(False)
    report["glb_bytes"] = os.path.getsize(glb)

meshes = [o for o in C_ROOT.all_objects if o.type == "MESH"]
report["materials"] = sorted({m.name for o in meshes for m in o.data.materials if m})
report["meshes_without_uv"] = [o.name for o in meshes if not o.data.uv_layers]
report["meshes_without_material"] = [o.name for o in meshes if not o.data.materials or not all(o.data.materials)]
report["degenerate_faces"] = {o.name: n for o in meshes if (n := sum(1 for p in o.data.polygons if p.area < 1e-7))}
report["non_unit_scale"] = [o.name for o in C_ROOT.all_objects if any(abs(x - 1) > 1e-6 for x in o.scale)]
report["rotated_objects"] = [o.name for o in C_ROOT.all_objects if any(abs(x) > 1e-6 for x in o.rotation_euler)]
report["tris_by_group"] = {c.name: sum(len(p.vertices) - 2 for o in c.objects if o.type == "MESH" for p in o.data.polygons)
                           for c in C_ROOT.children}

blend = "Desert_Merchant_blockout.blend" if BLOCKOUT else "Desert_Merchant.blend"
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, blend))
with open(os.path.join(OUT, f"report_{STAGE}.json"), "w") as fh:
    json.dump(report, fh, indent=1)
print("MERCHANT_REPORT " + json.dumps(report))
