"""Souverain des Dunes, desert crime lord boss (original design). Block figurine, 1 unit = 1 stud, Z up, faces -Y.

blender --background --python build_souverain.py -- <blockout|final> <out_dir>
"""
import bpy, bmesh, sys, os, json, math
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
STAGE = argv[0] if argv else "final"
OUT = os.path.abspath(argv[1]) if len(argv) > 1 else os.path.dirname(os.path.abspath(__file__))
BLOCKOUT = STAGE == "blockout"
REN = os.path.join(OUT, "renders_v2")
TEX = os.path.join(OUT, "textures")
os.makedirs(REN, exist_ok=True)
os.makedirs(TEX, exist_ok=True)
D = math.radians
TILE = 2.0  # studs covered by one texture repeat

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.name = "Souverain_des_Dunes"

# ---------------------------------------------------------------- collections
def coll(name, parent):
    c = bpy.data.collections.new(name)
    parent.children.link(c)
    return c


C_ROOT = coll("Souverain_des_Dunes", scene.collection)
C_HEAD = coll("Souverain_Head", C_ROOT)
C_TORSO = coll("Souverain_Torso", C_ROOT)
C_COAT = coll("Souverain_Coat", C_ROOT)
C_ARML = coll("Souverain_Arm_L_Hook", C_ROOT)
C_ARMR = coll("Souverain_Arm_R", C_ROOT)
C_LEGS = coll("Souverain_Legs", C_ROOT)
C_PRES = coll("Presentation", scene.collection)

# ------------------------------------------------------------------ materials
PAL = {
    "skin": "#C49B79", "skin_shadow": "#9C7458", "hair": "#1E1F26", "streak": "#B8B6C6",
    "vest": "#8C2F3A", "vest_line": "#E7D6AE", "cravat": "#2E8F86", "cravat_dark": "#226B66",
    "coat": "#2A2B3C", "stripe": "#BFA970", "lining": "#2F6E6A", "lining_dark": "#17272A",
    "scarf": "#D2BB8A", "scarf_dark": "#A6462F", "shirt": "#E6DCC8", "trousers": "#302731",
    "shoe": "#1F1A20", "sole": "#120F13", "gold": "#C99A45", "gold_hi": "#E2B552", "gold_pale": "#F8E39A", "gold_dark": "#6E5220", "mantle_under": "#4E2C22",
    "wood": "#5A3A26", "ember": "#E88A3C", "scar": "#A8705C", "stitch": "#4A2E28",
    "mouth": "#2A1618", "eye": "#EFE8D6", "pupil": "#17141A",
    "plinth": "#B89B6E", "plinth_top": "#CDB183", "grey": "#8C8C8C", "avatar": "#B5B5B5",
}


def hex_srgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]


def lin(c):
    return [(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c]


def save_img(name, px):
    n = px.shape[0]
    img = bpy.data.images.new(name, n, n, alpha=False)
    img.pixels.foreach_set(px.astype(np.float32).ravel())
    img.filepath_raw = os.path.join(TEX, name + ".png")
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def squares_image(name, base, amp=1.0, n=256):
    rng = np.random.default_rng(11)
    mult = np.ones((n, n), np.float32)
    yy, xx = np.mgrid[0:n, 0:n]

    def sq(cx, cy, s, d):
        mult[(((xx - cx) % n) < s) & (((yy - cy) % n) < s)] = 1.0 + d

    for _ in range(9):
        cx, cy = rng.integers(0, n, 2)
        s = int(rng.integers(34, 92))
        d = float(rng.choice([-1, 1])) * float(rng.uniform(0.07, 0.11)) * amp
        sq(cx, cy, s, d)
        i = int(s * 0.24)
        sq(cx + i, cy + i, s - 2 * i, -d * 0.9)
    px = np.ones((n, n, 4), np.float32)
    for i in range(3):
        px[..., i] = np.clip(base[i] * mult, 0, 1)
    return save_img(name, px)


def lines_image(name, base, line, count, width, both, n=256):
    """`count` lines per tile along u (and v when `both`): pinstripes or a windowpane grid."""
    px = np.ones((n, n, 4), np.float32)
    px[..., :3] = base
    yy, xx = np.mgrid[0:n, 0:n]
    step = n / count
    m = ((xx + step / 2) % step) < width
    if both:
        m |= ((yy + step / 2) % step) < width
    px[m, :3] = line
    return save_img(name, px)


MATS = {}


def make_mat(key, hexcol, rough=0.78, metallic=0.0, image=None):
    m = bpy.data.materials.new("Souverain_" + key)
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
    m.diffuse_color = lin(s) + [1]
    if image is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = image
        tex.location = (-320, 300)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    MATS[key] = m
    return m


if BLOCKOUT:
    make_mat("grey", PAL["grey"], 0.9)
else:
    for k in ("skin", "skin_shadow", "hair", "streak", "vest_line", "cravat", "cravat_dark", "lining_dark",
              "scarf", "scarf_dark", "mantle_under", "shirt", "sole", "wood", "ember", "scar", "stitch", "mouth", "eye", "pupil"):
        make_mat(k, PAL[k])
    make_mat("gold", PAL["gold"], 0.42, 0.55)
    make_mat("gold_hi", PAL["gold_hi"], 0.32, 0.6)
    make_mat("gold_pale", PAL["gold_pale"], 0.25, 0.5)
    make_mat("gold_dark", PAL["gold_dark"], 0.6, 0.5)
    S = hex_srgb
    make_mat("coat", PAL["coat"], image=lines_image("Souverain_coat_pinstripe", S(PAL["coat"]), S(PAL["stripe"]), 5, 4, False))
    make_mat("vest", PAL["vest"], image=lines_image("Souverain_vest_grid", S(PAL["vest"]), S(PAL["vest_line"]), 3, 9, True))
    make_mat("lining", PAL["lining"], image=squares_image("Souverain_lining_pattern", S(PAL["lining"])))
    make_mat("trousers", PAL["trousers"], image=squares_image("Souverain_trousers_pattern", S(PAL["trousers"])))
    make_mat("shoe", PAL["shoe"], 0.5, image=squares_image("Souverain_shoe_pattern", S(PAL["shoe"]), 1.3))
make_mat("plinth", PAL["plinth"], 0.9)
make_mat("plinth_top", PAL["plinth_top"], 0.9)
make_mat("plinth_rim", PAL["gold"], 0.45, 0.5)
make_mat("avatar", PAL["avatar"], 0.9)
PRES_KEYS = ("plinth", "plinth_top", "plinth_rim", "avatar")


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


def emp(name, parent, loc=(0, 0, 0), rot=(0, 0, 0), c=None):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = 0.5
    e.empty_display_type = "PLAIN_AXES"
    (c or C_ROOT).objects.link(e)
    e.parent = parent
    e.location = loc
    e.rotation_euler = rot
    return e


PARTS = []


def P(name, vf, mat, parent, c, bevel=0.08, seg=2, rot=None, detail=False, origin=None):
    """One named block. Coordinates are in the parent's frame."""
    if BLOCKOUT and detail:
        return None
    v, f = vf
    me = bpy.data.meshes.new(name)
    me.from_pydata(v, [], f)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=seg, profile=0.5,
                        affect="EDGES", clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if origin is None:
        lo = Vector((min(x.co.x for x in bm.verts), min(x.co.y for x in bm.verts), min(x.co.z for x in bm.verts)))
        hi = Vector((max(x.co.x for x in bm.verts), max(x.co.y for x in bm.verts), max(x.co.z for x in bm.verts)))
        ctr = (lo + hi) / 2
    else:
        ctr = Vector((0, 0, 0))
    uv = bm.loops.layers.uv.new("UVMap")
    uvk, q = 1.0, parent
    while q is not None:
        uvk *= q.scale[0]
        q = q.parent
    for face in bm.faces:
        n = face.normal
        a = max(range(3), key=lambda i: abs(n[i]))
        i, j = [k for k in range(3) if k != a]
        for lp in face.loops:
            lp[uv].uv = (lp.vert.co[i] * uvk / TILE, lp.vert.co[j] * uvk / TILE)
    if origin is None:
        bmesh.ops.translate(bm, verts=bm.verts, vec=-ctr)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    c.objects.link(ob)
    ob.parent = parent
    ob.location = ctr if origin is None else origin
    if rot:
        ob.rotation_euler = rot
    me.materials.append(M(mat))
    PARTS.append(ob)
    return ob


def sweep(pts, radii, sides=8, normal=(0, 0, 1), phase=0.0):
    """Faceted tube through `pts`; radii are (in-plane, along-normal) half sizes."""
    pts = [Vector(p) for p in pts]
    nrm = Vector(normal).normalized()
    v, f = [], []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        b = nrm.cross(t)
        if b.length < 1e-6:
            b = Vector((1, 0, 0)).cross(t)
        b.normalize()
        n2 = t.cross(b).normalized()
        w, th = radii[i]
        for k in range(sides):
            a = phase + 2 * math.pi * k / sides
            v.append(tuple(p + b * (math.cos(a) * w) + n2 * (math.sin(a) * th)))
    for i in range(len(pts) - 1):
        for k in range(sides):
            a, b2 = i * sides + k, i * sides + (k + 1) % sides
            f.append((a, b2, b2 + sides, a + sides))
    f.append(tuple(range(sides)))
    f.append(tuple(range((len(pts) - 1) * sides, len(pts) * sides)))
    return v, f


def limb(a, b, ra, rb, normal=(0, 1, 0)):
    """Square-section tapered block from a to b."""
    return sweep([a, b], [(ra * 1.414, ra * 1.414), (rb * 1.414, rb * 1.414)], 4, normal, math.pi / 4)


N = "Souverain_"
# ------------------------------------------------------------------- skeleton
ROOT = emp("Souverain_des_Dunes_Root", None)
PELVIS = emp(N + "Pelvis_PIV", ROOT, (0, 0, 0), c=C_LEGS)
TORSO = emp(N + "Torso_PIV", PELVIS, (0, 0, 5.5), (0, 0, D(10)), c=C_TORSO)
HEAD = emp(N + "Head_PIV", TORSO, (0, -0.1, 3.72), (D(11), 0, D(-12)), c=C_HEAD)
HEAD.scale = (0.86, 0.86, 0.86)

# ----------------------------------------------------------------------- legs
def leg(side, s, piv, rz):
    L = emp(N + f"Leg_{side}_PIV", PELVIS, piv, (0, 0, rz), c=C_LEGS)
    n = N + f"Leg_{side}_"
    sole = [(-0.5, 0.8), (0.5, 0.8), (0.58, -0.9), (0.0, -2.45), (-0.58, -0.9)]
    upper = [(-0.44, 0.74), (0.44, 0.74), (0.52, -0.85), (0.0, -2.26), (-0.52, -0.85)]
    P(n + "Sole", prism(sole, "Z", 0, 0.16), "sole", L, C_LEGS, 0.04, 1)
    P(n + "Shoe", prism(upper, "Z", 0.14, 0.62), "shoe", L, C_LEGS, 0.09, 1)
    P(n + "ShoeHeel", box(-0.46, 0.46, 0.2, 0.74, 0.14, 0.95), "shoe", L, C_LEGS, 0.08, 1)
    P(n + "ToeCap", prism([(0.3, -1.6), (0.0, -2.32), (-0.3, -1.6)], "Z", 0.3, 0.68), "gold", L, C_LEGS, 0.04, 1, detail=True)
    P(n + "Trouser", hexa((-0.44, 0.44, -0.46, 0.56, 0.8), (-0.62 - s * 0.36, 0.62 - s * 0.36, -0.66 - piv[1] * 0.6, 0.72 - piv[1] * 0.6, 5.5)),
      "trousers", L, C_LEGS, 0.08, 1)
    P(n + "Crease", box(-0.03, 0.03, -0.6, -0.5, 1.0, 3.4), "sole", L, C_LEGS, 0, detail=True)


leg("L", 1, (1.2, -0.85, 0), D(14))
leg("R", -1, (-1.2, 0.3, 0), D(-16))
P(N + "Pelvis", hexa((-1.2, 1.2, -0.8, 0.85, 4.6), (-1.42, 1.42, -0.92, 0.92, 5.7)), "trousers", PELVIS, C_LEGS, 0.1, 1)
P(N + "Belt", box(-1.46, 1.46, -0.97, 0.97, 5.25, 5.55), "sole", PELVIS, C_LEGS, 0.05, 1, detail=True)
P(N + "Belt_Buckle", box(-0.3, 0.3, -1.08, -0.96, 5.2, 5.6), "gold", PELVIS, C_LEGS, 0.04, 1, detail=True)

# ---------------------------------------------------------------------- torso
P(N + "Waistcoat", hexa((-1.4, 1.4, -1.0, 0.9, 0.0), (-1.85, 1.85, -1.2, 1.0, 2.55)), "vest", TORSO, C_TORSO, 0.09, 1)
P(N + "Shoulders", hexa((-1.85, 1.85, -1.2, 1.0, 2.55), (-1.35, 1.35, -0.85, 0.95, 3.3)), "shirt", TORSO, C_TORSO, 0.09, 1)
P(N + "Neck", box(-0.6, 0.6, -0.55, 0.6, 3.2, 3.95), "skin_shadow", TORSO, C_TORSO, 0.07, 1)
for side, s in (("L", 1), ("R", -1)):
    tri = [(s * 0.12, 3.28), (s * 1.25, 3.2), (s * 0.95, 2.35)]
    P(N + f"Waistcoat_Collar_{side}", prism(tri, "Y", -1.34, -1.14), "vest_line", TORSO, C_TORSO, 0.04, 1, detail=True)
for i, z in enumerate((0.35, 0.95, 1.55)):
    P(N + f"Waistcoat_Button_{i + 1}", box(-0.13, 0.13, -1.2 - 0.03 * i, -1.02, z - 0.13, z + 0.13), "gold", TORSO, C_TORSO, 0.04, 1, detail=True)
P(N + "Cravat_Knot", hexa((-0.3, 0.3, -1.42, -1.05, 2.72), (-0.42, 0.42, -1.4, -0.95, 3.2)), "cravat", TORSO, C_TORSO, 0.06, 1)
P(N + "Cravat_Fold_A", hexa((-0.62, 0.3, -1.42, -1.2, 1.75), (-0.36, 0.3, -1.4, -1.12, 2.8)), "cravat", TORSO, C_TORSO, 0.05, 1)
P(N + "Cravat_Fold_B", hexa((-0.1, 0.66, -1.36, -1.16, 1.95), (-0.2, 0.36, -1.36, -1.1, 2.8)), "cravat_dark", TORSO, C_TORSO, 0.05, 1)
P(N + "Cravat_Pin", box(-0.1, 0.1, -1.47, -1.38, 2.38, 2.58), "gold_hi", TORSO, C_TORSO, 0.03, 1, detail=True)

# ----------------------------------------------------------------------- coat
HEM = -4.3
P(N + "Coat_Back", hexa((-1.95, 2.3, 1.0, 1.5, HEM), (-2.75, 2.75, 1.0, 1.6, 2.5)), "coat", TORSO, C_COAT, 0.09, 1)
P(N + "Coat_BackLining", hexa((-1.8, 2.15, 0.9, 1.02, HEM + 0.12), (-2.4, 2.4, 0.9, 1.02, 0.0)), "lining", TORSO, C_COAT, 0.02, 1, detail=True)
P(N + "Coat_YokeBack", hexa((-2.75, 2.75, 0.2, 1.6, 2.5), (-2.1, 2.1, 0.3, 1.45, 3.4)), "coat", TORSO, C_COAT, 0.09, 1)
for side, s in (("L", 1), ("R", -1)):
    n = N + f"Coat_{side}_"
    sw = 0.55 if s > 0 else 0.0
    yb = 0.75 if s > 0 else 0.0  # the left front panel sweeps back and bares the forward leg  # the left tail swings out with the stance
    P(n + "Shoulder", hexa((s * 1.85, s * 3.1, -1.2, 1.6, 2.3), (s * 1.5, s * 2.6, -0.9, 1.45, 3.4)), "coat", TORSO, C_COAT, 0.12, 1)
    P(n + "Side", hexa((s * (1.72 + sw), s * (2.22 + sw), -0.95, 1.25, HEM), (s * 2.3, s * 2.95, -1.2, 1.55, 2.4)), "coat", TORSO, C_COAT, 0.09, 1)
    P(n + "SideLining", hexa((s * (1.64 + sw), s * (1.74 + sw), -0.85, 1.05, HEM + 0.12), (s * 2.1, s * 2.2, -1.05, 1.25, 0.4)), "lining", TORSO, C_COAT, 0.02, 1, detail=True)
    P(n + "Front", hexa((s * (1.42 + sw), s * (1.95 + sw), -1.28 + yb, -0.92 + yb, HEM + 0.08), (s * 2.05, s * 2.8, -1.48, -1.1, 2.4)), "coat", TORSO, C_COAT, 0.08, 1)
    P(n + "Lapel", hexa((s * 1.82, s * 2.15, -1.52, -1.36, 0.5), (s * 2.02, s * 2.72, -1.64, -1.46, 2.42)), "lining", TORSO, C_COAT, 0.05, 1)
    P(n + "Hem", hexa((s * (1.38 + sw), s * (2.27 + sw), -1.32 + yb, 1.3, HEM - 0.06), (s * (1.39 + sw), s * (2.28 + sw), -1.33 + yb, 1.3, HEM + 0.2)), "coat", TORSO, C_COAT, 0.06, 1, detail=True)
    # empty sleeve hanging at the side
    SL = emp(n + "Sleeve_PIV", TORSO, (s * 2.62, 0.95, 2.7), (D(-4), s * D(-2), 0), c=C_COAT)
    P(n + "Sleeve", hexa((-0.36, 0.36, -0.46, 0.46, -3.5), (-0.46, 0.46, -0.6, 0.6, 0.0)), "coat", SL, C_COAT, 0.09, 1)
    P(n + "SleeveCuff", box(-0.42, 0.42, -0.52, 0.52, -3.85, -3.4), "coat", SL, C_COAT, 0.07, 1)
    P(n + "SleeveOpening", box(-0.3, 0.3, -0.4, 0.4, -3.88, -3.8), "lining_dark", SL, C_COAT, 0, detail=True)
    for i in range(2):
        P(n + f"SleeveButton_{i + 1}", box(s * 0.4, s * 0.48, 0.05 + i * 0.24, 0.21 + i * 0.24, -3.72, -3.56), "gold", SL, C_COAT, 0.03, 1, detail=True)
P(N + "Coat_Back_Vent", box(0.1, 0.18, 1.52, 1.62, HEM, -1.2), "lining_dark", TORSO, C_COAT, 0, detail=True)
P(N + "Coat_Back_HalfBelt", box(-1.5, 1.5, 1.5, 1.68, -0.1, 0.4), "coat", TORSO, C_COAT, 0.05, 1, detail=True)
for i, x in enumerate((-1.2, 1.2)):
    P(N + f"Coat_Back_BeltButton_{i + 1}", box(x - 0.14, x + 0.14, 1.66, 1.74, 0.01, 0.29), "gold", TORSO, C_COAT, 0.04, 1, detail=True)
P(N + "Coat_Hem_Back", box(-2.0, 2.35, 0.98, 1.55, HEM - 0.06, HEM + 0.2), "coat", TORSO, C_COAT, 0.06, 1, detail=True)

# dune mantle: a dark underlayer from neck to shoulders, large pointed folds overlapping on top
P(N + "Mantle_Under_Back", hexa((-2.7, 2.7, 0.1, 1.8, 2.95), (-0.95, 0.95, 0.1, 1.05, 4.05)), "mantle_under", TORSO, C_COAT, 0.1, 1)
for side, s in (("L", 1), ("R", -1)):
    P(N + f"Mantle_Under_{side}", hexa((s * 1.55, s * 2.75, -1.25, 0.3, 2.95), (s * 0.62, s * 1.0, -0.45, 0.3, 3.9)), "mantle_under", TORSO, C_COAT, 0.1, 1)
FOLDS = [(-38, 1.75, "scarf"), (-2, 2.0, "scarf"), (40, 1.8, "scarf_dark"), (90, 2.05, "scarf"), (140, 1.8, "scarf"), (182, 2.0, "scarf_dark"), (218, 1.75, "scarf")]
for i, (deg, ln, key) in enumerate(FOLDS):
    a = D(deg)
    P(N + f"Mantle_Fold_{i + 1}", hexa((-0.72, 0.72, -0.3, 0.3, 0), (-0.16, 0.16, -0.12, 0.12, ln)), key, TORSO, C_COAT, 0.08, 1,
      origin=(0.85 * math.cos(a), 0.25 + 0.7 * math.sin(a), 3.9 - 0.12 * (i % 2)), rot=(D(-127 + 5 * (i % 2)), 0, a - math.pi / 2), detail=(i % 2 == 1))

# ----------------------------------------------------------------------- arms
# right arm: dropped beside the hip, fingers loosely curled
SR, ER, WR = Vector((-1.85, -0.4, 2.6)), Vector((-2.3, -1.45, 0.75)), Vector((-2.4, -1.8, -0.95))
P(N + "Arm_R_Upper", limb(SR, ER, 0.38, 0.34), "shirt", TORSO, C_ARMR, 0.06, 1)
P(N + "Arm_R_Forearm", limb(ER, WR, 0.34, 0.29), "shirt", TORSO, C_ARMR, 0.06, 1)
dR = (WR - ER).normalized()
P(N + "Arm_R_Cuff", limb(WR - dR * 0.25, WR + dR * 0.08, 0.35, 0.35), "vest_line", TORSO, C_ARMR, 0.04, 1, detail=True)
P(N + "Arm_R_Hand", limb(WR, WR + dR * 0.6, 0.3, 0.33), "skin", TORSO, C_ARMR, 0.08, 1)
K1 = WR + dR * 0.55
K2 = K1 + Vector((0.08, -0.3, -0.36))
K3 = K2 + Vector((0.12, 0.05, -0.3))
P(N + "Arm_R_Fingers_A", limb(K1, K2, 0.3, 0.27), "skin", TORSO, C_ARMR, 0.06, 1)
P(N + "Arm_R_Fingers_B", limb(K2, K3 + Vector((0.1, 0.22, 0.02)), 0.26, 0.2), "skin", TORSO, C_ARMR, 0.05, 1, detail=True)
P(N + "Arm_R_Thumb", limb(WR + dR * 0.25 + Vector((0.3, -0.1, 0)), WR + dR * 0.7 + Vector((0.42, -0.22, 0)), 0.14, 0.11), "skin", TORSO, C_ARMR, 0.04, 1, detail=True)
P(N + "Arm_R_Ring", limb(K1 + (K2 - K1) * 0.35, K1 + (K2 - K1) * 0.6, 0.32, 0.31), "gold", TORSO, C_ARMR, 0.02, 1, detail=True)

# left arm: elbow forward, the hook carried at the lower ribs, its broad face to the hero camera
SLv, EL = Vector((1.85, -0.4, 2.6)), Vector((2.65, -1.55, 0.95))
dL = Vector((0.93, 0.16, 0.12)).normalized()
P(N + "Arm_L_Upper", limb(SLv, EL, 0.38, 0.34), "shirt", TORSO, C_ARML, 0.06, 1)
P(N + "Arm_L_Forearm", limb(EL, EL + dL * 0.9, 0.34, 0.32), "shirt", TORSO, C_ARML, 0.06, 1)
toCam = Vector((0.38, -0.91, 0.15))  # hero camera, seen from the turned chest
nH = (toCam - dL * toCam.dot(dL)).normalized()
uH = dL.cross(nH).normalized()
if uH.z > 0:
    uH = -uH  # the J hangs below the forearm


def at(a):
    return EL + dL * a


def ring(a0, a1, r0, r1):
    return sweep([at(a0), at(a1)], [(r0, r0), (r1, r1)], 8, nH)


P(N + "Hook_Socket_Core", ring(0.7, 1.8, 0.47, 0.36), "gold_dark", TORSO, C_ARML, 0, 1)
P(N + "Hook_Socket_Cuff", ring(0.5, 0.85, 0.66, 0.62), "gold", TORSO, C_ARML, 0.05, 1)
P(N + "Hook_Socket_Housing_A", ring(0.82, 1.18, 0.57, 0.52), "gold", TORSO, C_ARML, 0.04, 1)
P(N + "Hook_Socket_Housing_B", ring(1.3, 1.68, 0.5, 0.44), "gold", TORSO, C_ARML, 0.04, 1)
P(N + "Hook_Socket_Rim", ring(1.65, 1.9, 0.55, 0.52), "gold_hi", TORSO, C_ARML, 0.05, 1)
for i, ang in enumerate((40, 160, 280)):
    off = (uH * math.cos(D(ang)) + nH * math.sin(D(ang))) * 0.6
    P(N + f"Hook_Socket_Rivet_{i + 1}", sweep([at(0.6) + off, at(0.75) + off], [(0.09, 0.09)] * 2, 6, nH), "gold_pale", TORSO, C_ARML, 0, 1, detail=True)

# profile of the J in (along the forearm, below it): short shank, broad outer shoulder,
# tight inner bend, the last third curling up and back toward the opening
PROFILE = [(0.0, 0.0), (0.5, 0.0), (1.1, 0.1), (1.58, 0.5), (1.78, 1.1), (1.6, 1.7), (1.15, 2.0), (0.72, 1.86), (0.56, 1.46), (0.7, 1.08)]


def catmull(p, per=6):
    q = [p[0]] + list(p) + [p[-1]]
    out = []
    for i in range(1, len(q) - 2):
        for k in range(per):
            t = k / per
            a, b, c, d = (Vector(x) for x in q[i - 1:i + 3])
            out.append(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t ** 3))
    out.append(Vector(p[-1]))
    return out


H0 = at(1.85)
prof = catmull(PROFILE)
pts = [H0 + dL * p.x + uH * p.y for p in prof]
rad = []
for i in range(len(pts)):
    t = i / (len(pts) - 1)
    w = 0.42 if t < 0.62 else 0.42 * (1 - (t - 0.62) / 0.38) ** 0.85 + 0.02
    rad.append((w, w * 0.72))
P(N + "Hook_Blade", sweep(pts, rad, 8, nH), "gold_hi", TORSO, C_ARML, 0, 1)
cen = sum(pts, Vector()) / len(pts)
ridge, rr = [], []
for i in range(1, len(pts) - 3):
    tg = (pts[i + 1] - pts[i - 1]).normalized()
    out_dir = nH.cross(tg).normalized()
    if out_dir.dot(pts[i] - cen) < 0:
        out_dir = -out_dir
    ridge.append(pts[i] + out_dir * rad[i][0] * 0.97)
    rr.append((0.055, max(0.03, rad[i][1] * 0.45)))
P(N + "Hook_Ridge", sweep(ridge, rr, 4, nH, math.pi / 4), "gold_pale", TORSO, C_ARML, 0, 1, detail=True)

# ----------------------------------------------------------------------- head
P(N + "Head_Jaw", hexa((-0.72, 0.72, -1.22, 0.5, 0.0), (-1.08, 1.08, -1.28, 0.9, 0.95)), "skin", HEAD, C_HEAD, 0.09, 1)
P(N + "Head_Chin", hexa((-0.55, 0.55, -1.36, -1.05, -0.06), (-0.62, 0.62, -1.4, -1.05, 0.42)), "skin", HEAD, C_HEAD, 0.07, 1)
P(N + "Head_Face", box(-1.1, 1.1, -1.26, 1.0, 0.9, 1.9), "skin", HEAD, C_HEAD, 0.08, 1)
P(N + "Head_Cranium", hexa((-1.12, 1.12, -1.2, 1.2, 1.85), (-0.98, 0.98, -0.95, 1.1, 2.6)), "skin", HEAD, C_HEAD, 0.09, 1)
P(N + "Head_BrowRidge", box(-1.13, 1.13, -1.42, -1.12, 1.8, 2.02), "skin", HEAD, C_HEAD, 0.05, 1)
P(N + "Head_Nose", prism([(-1.22, 1.86), (-1.22, 1.02), (-1.74, 1.08), (-1.44, 1.78)], "X", -0.19, 0.19), "skin", HEAD, C_HEAD, 0.05, 1)
P(N + "Head_NoseTip", box(-0.25, 0.25, -1.76, -1.36, 1.0, 1.22), "skin", HEAD, C_HEAD, 0.06, 1, detail=True)
for side, s in (("L", 1), ("R", -1)):
    n = N + f"Head_{side}_"
    P(n + "Cheekbone", hexa((s * 0.62, s * 1.18, -1.34, -0.3, 1.02), (s * 0.55, s * 1.2, -1.3, -0.2, 1.42)), "skin", HEAD, C_HEAD, 0.06, 1)
    P(n + "CheekHollow", box(s * 0.84, s * 1.09, -1.275, -1.2, 0.5, 0.86), "skin_shadow", HEAD, C_HEAD, 0.02, 1, detail=True)
    P(n + "Socket", box(s * 0.26, s * 1.0, -1.3, -1.2, 1.42, 1.8), "skin_shadow", HEAD, C_HEAD, 0.02, 1, detail=True)
    P(n + "Eye", box(s * 0.33, s * 0.94, -1.33, -1.22, 1.47, 1.7), "eye", HEAD, C_HEAD, 0.01, 1, detail=True)
    cx = s * 0.62 + 0.05
    P(n + "Pupil", box(cx - 0.12, cx + 0.12, -1.36, -1.25, 1.47, 1.63), "pupil", HEAD, C_HEAD, 0, detail=True)
    P(n + "Lid", box(s * 0.28, s * 0.99, -1.41, -1.22, 1.585, 1.78), "skin", HEAD, C_HEAD, 0.02, 1, detail=True)
    P(n + "LidLine", box(s * 0.3, s * 0.97, -1.415, -1.3, 1.565, 1.6), "skin_shadow", HEAD, C_HEAD, 0, detail=True)
    bz = -0.07 if s < 0 else 0.0  # the right brow sits a little lower
    brow = [(s * 0.1, 1.74 + bz), (s * 1.1, 1.98 + bz), (s * 1.12, 2.1 + bz), (s * 0.55, 2.08 + bz), (s * 0.1, 2.0 + bz)]
    P(n + "Brow", prism(brow, "Y", -1.56, -1.3), "hair", HEAD, C_HEAD, 0.04, 1)
    P(n + "Ear", box(s * 1.05, s * 1.3, -0.1, 0.4, 1.1, 1.75), "skin", HEAD, C_HEAD, 0.06, 1)
    P(n + "Sideburn", box(s * 1.06, s * 1.14, -0.5, -0.12, 1.1, 2.0), "hair", HEAD, C_HEAD, 0.03, 1, detail=True)
P(N + "Head_L_Earring", box(1.14, 1.4, 0.02, 0.28, 0.82, 1.14), "gold_hi", HEAD, C_HEAD, 0.05, 1, detail=True)

# closed lips with a one-sided curl; a short stub pipe clamped at the other corner
P(N + "Head_Mouth", box(-0.34, 0.4, -1.31, -1.24, 0.6, 0.67), "mouth", HEAD, C_HEAD, 0, detail=True)
P(N + "Head_Smirk", box(0.36, 0.7, -1.31, -1.24, 0.6, 0.67), "mouth", HEAD, C_HEAD, 0, rot=(0, D(-36), 0), detail=True)
P(N + "Head_SmirkCrease", box(0.72, 0.78, -1.3, -1.24, 0.72, 1.0), "skin_shadow", HEAD, C_HEAD, 0, rot=(0, D(-14), 0), detail=True)
P(N + "Head_LowerLip", box(-0.26, 0.3, -1.31, -1.25, 0.47, 0.53), "skin_shadow", HEAD, C_HEAD, 0, detail=True)
PA, PB = Vector((-0.4, -1.22, 0.63)), Vector((-0.58, -1.72, 0.56))
P(N + "Pipe_Stem", limb(PA, PB, 0.09, 0.1), "wood", HEAD, C_HEAD, 0.02, 1, detail=True)
P(N + "Pipe_Bowl", limb(PB + Vector((0, 0, -0.16)), PB + Vector((-0.02, -0.03, 0.3)), 0.15, 0.19), "wood", HEAD, C_HEAD, 0.03, 1, detail=True)
P(N + "Pipe_Band", limb(PB + Vector((-0.02, -0.02, 0.17)), PB + Vector((-0.02, -0.03, 0.27)), 0.2, 0.205), "gold", HEAD, C_HEAD, 0.01, 1, detail=True)
P(N + "Pipe_Ember", limb(PB + Vector((-0.02, -0.03, 0.29)), PB + Vector((-0.02, -0.03, 0.33)), 0.12, 0.12), "ember", HEAD, C_HEAD, 0, detail=True)

# goatee and a diagonal stitched scar from the right brow to the left jaw
P(N + "Head_Goatee", prism([(-0.36, 0.3), (0.36, 0.3), (0.0, -0.5)], "Y", -1.46, -1.2), "hair", HEAD, C_HEAD, 0.04, 1)
def strip(a, b, w, depth):
    return sweep([a, b], [(w * 1.414, depth * 1.414)] * 2, 4, (0, -1, 0), math.pi / 4)


# one seam set into the skin: forehead, bridge of the nose, left cheek, jaw
SEAM = [[(-0.72, -1.075, 2.3), (-0.44, -1.1, 2.12)],
        [(-0.17, -1.475, 1.74), (0.17, -1.46, 1.6)],
        [(0.24, -1.262, 1.36), (0.56, -1.262, 1.3)],
        [(0.6, -1.325, 1.24), (0.92, -1.335, 1.08)],
        [(0.96, -1.262, 0.94), (1.05, -1.272, 0.6)]]
for i, (a, b) in enumerate(SEAM):
    a, b = Vector(a), Vector(b)
    P(N + f"Scar_{i + 1}", strip(a, b, 0.04, 0.012), "scar", HEAD, C_HEAD, 0, detail=True)
    mid = (a + b) / 2 + Vector((0, -0.006, 0))
    perp = Vector((-(b - a).z, 0, (b - a).x)).normalized()
    P(N + f"Scar_Stitch_{i + 1}", strip(mid - perp * 0.09, mid + perp * 0.09, 0.018, 0.012), "stitch", HEAD, C_HEAD, 0, detail=True)

# hair: slicked back from a peaked hairline, one silver lock, angular locks at the nape
P(N + "Hair_Cap", hexa((-1.16, 1.16, -1.0, 1.3, 2.38), (-0.95, 0.95, -0.3, 1.45, 3.0)), "hair", HEAD, C_HEAD, 0.1, 1)
P(N + "Hair_Back", hexa((-1.14, 1.14, 0.9, 1.5, 0.75), (-1.1, 1.1, 0.9, 1.55, 2.7)), "hair", HEAD, C_HEAD, 0.09, 1)
P(N + "Hair_Peak", prism([(-0.6, 2.42), (0.6, 2.42), (0.0, 2.1)], "Y", -1.24, -1.02), "hair", HEAD, C_HEAD, 0.03, 1)


def lock(name, base, rot, l1, w, t, bend, l2, mat="hair"):
    a = P(name + "_A", hexa((-w / 2, w / 2, -t / 2, t / 2, 0), (-w * 0.4, w * 0.4, -t * 0.4, t * 0.4, l1)),
          mat, HEAD, C_HEAD, 0.05, 1, origin=base, rot=rot)
    if a is not None:
        P(name + "_B", hexa((-w * 0.42, w * 0.42, -t * 0.42, t * 0.42, 0), (-w * 0.12, w * 0.12, -t * 0.15, t * 0.15, l2)),
          mat, a, C_HEAD, 0.04, 1, origin=(0, 0, l1 * 0.88), rot=bend)


for i, x in enumerate((-0.72, -0.24, 0.24, 0.72)):
    lock(N + f"Hair_Sweep_{i + 1}", (x, -1.08, 2.4), (D(-58), 0, D(-5) * (i - 1.5)), 1.25, 0.52, 0.34, (D(-30), 0, 0), 1.0,
         "streak" if i == 2 else "hair")
for i, (x, rz) in enumerate(((-0.8, 16), (0.0, 0), (0.8, -16))):
    lock(N + f"Hair_Nape_{i + 1}", (x * 0.8, 1.4, 1.2), (D(-160), 0, D(rz)), 0.7, 0.55, 0.34, (D(14), 0, 0), 0.5)
if not BLOCKOUT:
    lock(N + "Hair_Temple_Strand", (1.0, -1.05, 2.42), (D(172), D(-20), 0), 0.3, 0.13, 0.1, (D(-25), 0, 0), 0.22)

# ----------------------------------------------------------- presentation set
def pres_mesh(name, vf, mat, bevel=0.05):
    v, f = vf
    me = bpy.data.meshes.new(name)
    me.from_pydata(v, [], f)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    C_PRES.objects.link(ob)
    me.materials.append(MATS[mat])
    return ob


def octagon(r):
    return [(r * math.cos(D(22.5 + 45 * i)), r * math.sin(D(22.5 + 45 * i))) for i in range(8)]


pres_mesh("Plinth_Base", prism(octagon(6.4), "Z", -0.75, -0.2), "plinth", 0.08)
pres_mesh("Plinth_BrassRim", prism(octagon(6.48), "Z", -0.2, -0.1), "plinth_rim", 0.03)
pres_mesh("Plinth_Top", prism(octagon(6.25), "Z", -0.1, 0.0), "plinth_top", 0.04)
AV = [("Legs", (-0.98, 0.98, -0.5, 0.5, 0, 2)), ("Torso", (-1, 1, -0.5, 0.5, 2, 4)), ("ArmL", (1.02, 2, -0.5, 0.5, 2, 4)),
      ("ArmR", (-2, -1.02, -0.5, 0.5, 2, 4)), ("Head", (-0.6, 0.6, -0.6, 0.6, 4, 5))]
AVATAR = []
for n, b in AV:
    o = pres_mesh("ScaleAvatar_5stud_" + n, box(*b), "avatar", 0.06)
    o.location = (-7.4, -0.5, 0)
    AVATAR.append(o)
o = pres_mesh("ScaleAvatar_Pad", prism(octagon(1.9), "Z", -0.75, 0.0), "plinth", 0.05)
o.location = (-7.4, -0.5, 0)
AVATAR.append(o)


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
    ob.location = d * 30 + Vector((0, 0, 6))
    ob.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return ob


HERO_AZ = -33
light("Key_UpperLeft", "SUN", 28, 50, 3.3, (1.0, 0.96, 0.9), 30)
light("Fill_Front", "SUN", -70, 10, 0.7, (0.82, 0.84, 1.0), 40)
light("Rim_Soft", "SUN", -158, 26, 4.2, (1.0, 0.8, 0.6), 12)

world = bpy.data.worlds.new("Plum_Backdrop")
if not world.node_tree:
    world.use_nodes = True
scene.world = world
wn = world.node_tree
wn.nodes.clear()
lp = wn.nodes.new("ShaderNodeLightPath")
bg_cam = wn.nodes.new("ShaderNodeBackground")
bg_cam.inputs[0].default_value = lin(hex_srgb("#5B4460")) + [1]
bg_amb = wn.nodes.new("ShaderNodeBackground")
bg_amb.inputs[0].default_value = (0.4, 0.37, 0.44, 1)
bg_amb.inputs[1].default_value = 0.6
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
        dist = 60
    cd.clip_end = 1000
    ob.location = t + d * dist
    ob.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    return ob


CAM_HERO = camera("CAM_Hero_ThreeQuarter", (1.0, -0.6, 5.9), HERO_AZ, 9, 16.5, 180)
CAM_FRONT = camera("CAM_Front", (0.6, 0, 6.0), 0, 0, 15.5)
CAM_FRONT_WIDE = camera("CAM_Front_Wide", (1.6, 0, 6.0), 0, 0, 15.5)
CAM_SIDE = camera("CAM_Profile", (0, -0.6, 6.0), -90, 0, 15.5)
CAM_FACE = camera("CAM_Face_CloseUp", (0.1, -1.2, 10.55), -24, 3, 4.6, 180)
CAM_BLOCK = camera("CAM_Blockout_Scale", (-1.6, -0.6, 5.9), HERO_AZ, 9, 17.5, 180)
CAM_BACK = camera("CAM_Back_Check", (0, 0.5, 5.9), 150, 12, 16.0, 180)
CAM_PLAYER = camera("CAM_Player_LowThreeQuarter", (1.1, -0.6, 6.3), -30, -9, 17.0, 120)
CAM_HOOK = camera("CAM_Hook_CloseUp", (4.9, -1.4, 5.9), HERO_AZ, 6, 6.0, 180)
CAM_HEAD = camera("CAM_Head_Thumb", (0.0, -1.0, 10.55), -12, -4, 3.9, 180)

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
TORSO.location.z += 12.0 - (hi.z - lo.z)
bpy.context.view_layer.update()
lo, hi = bounds(PARTS)
head_lo = bounds(named("Head_Chin"))[0].z
report = {
    "stage": STAGE, "parts": len(PARTS), "torso_pivot_z": round(TORSO.location.z, 4),
    "tris": sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in PARTS),
    "min": [round(v, 4) for v in lo], "max": [round(v, 4) for v in hi],
    "height_soles_to_crown": round(hi.z - lo.z, 4),
    "sole_L_min_z": round(bounds(named("Leg_L_Sole"))[0].z, 5),
    "sole_R_min_z": round(bounds(named("Leg_R_Sole"))[0].z, 5),
    "coat_hem_min_z": round(bounds(named("Coat_"))[0].z, 4),
    "head_height": round(hi.z - head_lo, 3),
    "heads_tall": round((hi.z - lo.z) / (hi.z - head_lo), 2),
    "shoulder_width": round(bounds(named("Shoulder"))[1].x - bounds(named("Shoulder"))[0].x, 3),
    "hook_max_x": round(bounds(named("Hook_Blade"))[1].x, 3),
    "coat_max_x": round(bounds(named("Coat_"))[1].x, 3),
    "hook_side": "character left (+X, viewer's right from the front)" if bounds(named("Hook_Blade"))[0].x > 0 else "WRONG SIDE",
}

# -------------------------------------------------------------------- renders
try:
    scene.render.engine = "BLENDER_EEVEE"
except TypeError:
    scene.render.engine = "BLENDER_EEVEE_NEXT"
try:
    scene.eevee.taa_render_samples = 48
except Exception:
    pass
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.file_format = "PNG"
scene.render.film_transparent = False
scene.render.use_freestyle = True
scene.render.line_thickness = 1.5
vl = bpy.context.view_layer
fs = vl.freestyle_settings
ls = fs.linesets[0] if len(fs.linesets) else fs.linesets.new("Contour")
ls.select_silhouette = True
ls.select_border = True
ls.select_crease = False
ls.select_external_contour = True
if ls.linestyle is None:
    ls.linestyle = bpy.data.linestyles.new("Souverain_Contour")
ls.linestyle.color = (0.07, 0.045, 0.085)
ls.linestyle.thickness = 1.5


def render(cam, name, w, h, avatar=False):
    for o in AVATAR:
        o.hide_render = not avatar
    scene.camera = cam
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.resolution_percentage = 100
    scene.render.filepath = os.path.join(REN, name)
    bpy.ops.render.render(write_still=True)


if BLOCKOUT:
    render(CAM_BLOCK, "01_blockout_scale.png", 1000, 1000, True)
    render(CAM_FRONT, "01_blockout_front.png", 800, 1000)
    render(CAM_BLOCK, "01_blockout_thumb.png", 160, 160, True)
else:
    render(CAM_FRONT, "03_front.png", 1200, 1500)
    render(CAM_FRONT_WIDE, "03_front_wide.png", 1400, 1500)
    render(CAM_HERO, "02_hero.png", 1200, 1500)
    render(CAM_PLAYER, "07_player_low.png", 1200, 1500)
    render(CAM_HOOK, "08_hook_closeup.png", 1200, 1200)
    render(CAM_FACE, "04_face.png", 1200, 1200)
    render(CAM_BACK, "05_back.png", 900, 1125)
    render(CAM_SIDE, "06_profile.png", 900, 1125)
    # face check: flat light, thumbnail size
    LIGHTS = [o for o in C_PRES.objects if o.type == "LIGHT"]
    for o in LIGHTS:
        o.hide_render = True
    bg_amb.inputs[1].default_value = 2.2
    render(CAM_HEAD, "09_head_flat_thumb.png", 128, 128)
    render(CAM_HEAD, "09_head_flat.png", 700, 700)
    bg_amb.inputs[1].default_value = 0.6
    # hook check: solid black silhouette from the hero camera
    black = bpy.data.materials.new("CHECK_Black")
    black.use_nodes = True
    black.node_tree.nodes.clear()
    em = black.node_tree.nodes.new("ShaderNodeEmission")
    em.inputs[0].default_value = (0, 0, 0, 1)
    mo = black.node_tree.nodes.new("ShaderNodeOutputMaterial")
    black.node_tree.links.new(em.outputs[0], mo.inputs[0])
    vl.material_override = black
    scene.render.use_freestyle = False
    bg_cam.inputs[0].default_value = (1, 1, 1, 1)
    render(CAM_HERO, "10_hook_silhouette.png", 800, 1000)
    vl.material_override = None
    bpy.data.materials.remove(black)
    scene.render.use_freestyle = True
    bg_cam.inputs[0].default_value = lin(hex_srgb("#5B4460")) + [1]
    for o in LIGHTS:
        o.hide_render = False
    for o in AVATAR:
        o.hide_render = True
    scene.camera = CAM_HERO
    scene.render.resolution_x, scene.render.resolution_y = 1200, 1500
    scene.render.filepath = "//renders/"
    for o in bpy.data.objects:
        o.select_set(False)
    for o in C_ROOT.all_objects:
        o.select_set(True)
    glb = os.path.join(OUT, "Souverain_des_Dunes_V2.glb")
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_cameras=False, export_lights=False)
    for o in bpy.data.objects:
        o.select_set(False)
    report["glb_bytes"] = os.path.getsize(glb)

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "Souverain_des_Dunes_V2.blend"))
with open(os.path.join(OUT, f"report_{STAGE}.json"), "w") as fh:
    json.dump(report, fh, indent=1)
print("SOUV_REPORT " + json.dumps(report))
