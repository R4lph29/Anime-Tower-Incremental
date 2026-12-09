"""Ronce, zone 01 guardian. Block figurine, 1 unit = 1 stud, Z up, faces -Y.

blender --background --python build_ronce.py -- <blockout|final> <out_dir>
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
TILE = 2.0  # studs covered by one texture repeat

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.name = "Ronce_Zone01"

# ---------------------------------------------------------------- collections
def coll(name, parent):
    c = bpy.data.collections.new(name)
    parent.children.link(c)
    return c

C_ROOT = coll("Ronce_Zone01", scene.collection)
C_HEAD = coll("Ronce_Head", C_ROOT)
C_TORSO = coll("Ronce_Torso", C_ROOT)
C_COAT = coll("Ronce_Coat", C_ROOT)
C_ARML = coll("Ronce_Arm_L", C_ROOT)
C_ARMR = coll("Ronce_Arm_R", C_ROOT)
C_LEGS = coll("Ronce_Legs", C_ROOT)
C_PRES = coll("Presentation", scene.collection)

# ------------------------------------------------------------------ materials
PAL = {
    "skin": "#9995C2", "skin_shadow": "#64638C", "hair": "#202337", "coat": "#233C50",
    "lining": "#80AE91", "sash": "#B9544D", "sash_dark": "#96403C", "trousers": "#383949",
    "teeth": "#F4E7CB", "brass": "#C59A58", "mouth": "#1C121C", "eye": "#EFE8CF",
    "pupil": "#15131D", "boot": "#262838", "boot_cuff": "#34364A", "sole": "#14151E",
    "plinth": "#4F4257", "plinth_top": "#675872", "grey": "#8C8C8C", "avatar": "#B5B5B5",
}
PATTERNED = {"coat", "trousers", "skin_pat", "boot"}


def hex_srgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]


def lin(c):
    return [(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c]


def pattern_image(name, base, amp=1.0, n=256):
    """Tileable square-on-square marks in neighbouring values of the base colour."""
    rng = np.random.default_rng(7)
    mult = np.ones((n, n), np.float32)
    yy, xx = np.mgrid[0:n, 0:n]

    def sq(cx, cy, s, d):
        m = (((xx - cx) % n) < s) & (((yy - cy) % n) < s)
        mult[m] = 1.0 + d

    for _ in range(9):
        cx, cy = rng.integers(0, n, 2)
        s = int(rng.integers(34, 92))
        d = float(rng.choice([-1, 1])) * float(rng.uniform(0.07, 0.11)) * amp
        sq(cx, cy, s, d)
        i = int(s * 0.24)
        sq(cx + i, cy + i, s - 2 * i, -d * 0.9)
        if rng.random() < 0.6:
            k = int(s * 0.38)
            sq(cx + s - k // 2, cy + s - k // 2, k, d * 1.5)
    px = np.ones((n, n, 4), np.float32)
    for i in range(3):
        px[..., i] = np.clip(base[i] * mult, 0, 1)
    img = bpy.data.images.new(name, n, n, alpha=False)
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = os.path.join(TEX, name + ".png")
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


MATS = {}


def make_mat(key, hexcol, rough=0.78, metallic=0.0, pattern=False, amp=1.0):
    m = bpy.data.materials.new("Ronce_" + key)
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
    if pattern:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = pattern_image("Ronce_" + key + "_pattern", s, amp)
        tex.location = (-320, 300)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    MATS[key] = m
    return m


if BLOCKOUT:
    make_mat("grey", PAL["grey"], 0.9)
else:
    for k in ("skin", "skin_shadow", "hair", "lining", "sash", "sash_dark", "teeth", "mouth",
              "eye", "pupil", "boot_cuff", "sole"):
        make_mat(k, PAL[k])
    make_mat("brass", PAL["brass"], 0.45, 0.35)
    make_mat("coat", PAL["coat"], pattern=True)
    make_mat("trousers", PAL["trousers"], pattern=True)
    make_mat("boot", PAL["boot"], 0.6, pattern=True)
    make_mat("skin_pat", PAL["skin"], pattern=True, amp=0.5)
make_mat("plinth", PAL["plinth"], 0.9)
make_mat("plinth_top", PAL["plinth_top"], 0.9)
make_mat("avatar", PAL["avatar"], 0.9)


def M(key):
    if BLOCKOUT and key not in ("plinth", "plinth_top", "avatar"):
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


# ------------------------------------------------------------------- skeleton
ROOT = emp("Ronce_Zone01_Root", None)
PELVIS = emp("Ronce_Pelvis_PIV", ROOT, (0, 0.05, 0), c=C_LEGS)
TORSO = emp("Ronce_Torso_PIV", PELVIS, (0, 0, 5.3), (0, 0, D(-8)), c=C_TORSO)
HEAD = emp("Ronce_Head_PIV", TORSO, (0, -0.15, 3.5), (D(7), 0, D(9)), c=C_HEAD)
HEAD.scale = (0.9, 0.9, 0.9)
NOSE = emp("Ronce_Nose_PIV", HEAD, (0, -2.1, 2.06), (D(-13), 0, 0), c=C_HEAD)

# ----------------------------------------------------------------------- legs
def leg(side, s, piv, rz, hip):
    L = emp(f"Ronce_Leg_{side}_PIV", PELVIS, piv, (0, 0, rz), c=C_LEGS)
    n = f"Ronce_Leg_{side}_"
    P(n + "Sole", box(-1.07, 1.07, -2.05, 1.2, 0, 0.3), "sole", L, C_LEGS, 0.05)
    P(n + "BootFoot", hexa((-1.0, 1.0, -1.9, 1.12, 0.26), (-0.95, 0.95, -1.45, 1.12, 1.1)), "boot", L, C_LEGS, 0.1)
    P(n + "BootToe", hexa((-1.04, 1.04, -2.0, -1.15, 0.26), (-0.97, 0.97, -1.72, -1.15, 0.88)), "boot_cuff", L, C_LEGS, 0.1)
    P(n + "BootShaft", hexa((-0.9, 0.9, -0.75, 1.05, 1.0), (-1.0, 1.0, -0.9, 1.15, 2.1)), "boot", L, C_LEGS, 0.08)
    P(n + "BootCuff", box(-1.13, 1.13, -1.03, 1.28, 1.82, 2.38), "boot_cuff", L, C_LEGS, 0.09)
    P(n + "Buckle", box(-0.3, 0.3, -1.12, -0.98, 1.92, 2.28), "brass", L, C_LEGS, 0.03, 1, detail=True)
    hx, hy = hip
    P(n + "Trouser", hexa((-0.95, 0.95, -0.8, 1.1, 2.2), (hx - 0.95, hx + 0.95, hy - 1.05, hy + 1.05, 4.4)),
      "trousers", L, C_LEGS, 0.1)


leg("L", 1, (1.3, -0.75, 0), D(10), (-0.3, 0.8))
leg("R", -1, (-1.3, 0.35, 0), D(-12), (0.3, -0.3))

P("Ronce_Pelvis", hexa((-1.95, 1.95, -1.2, 1.25, 3.95), (-1.9, 1.9, -1.25, 1.3, 5.1)), "trousers", PELVIS, C_LEGS, 0.1)
P("Ronce_Sash", box(-2.0, 2.0, -1.36, 1.4, 4.82, 5.7), "sash", PELVIS, C_TORSO, 0.1)
P("Ronce_Sash_Fold", box(-2.05, 2.05, -1.42, 1.46, 5.12, 5.42), "sash_dark", PELVIS, C_TORSO, 0.04, 1, detail=True)
P("Ronce_Sash_Knot", box(-1.05, -0.3, -1.78, -1.3, 4.85, 5.6), "sash", PELVIS, C_TORSO, 0.1, detail=True)
P("Ronce_Sash_Tail_A", hexa((-1.2, -0.75, -1.72, -1.5, 3.4), (-1.0, -0.55, -1.7, -1.42, 5.0)), "sash", PELVIS, C_TORSO, 0.05, detail=True)
P("Ronce_Sash_Tail_B", hexa((-0.6, -0.2, -1.66, -1.46, 3.95), (-0.75, -0.35, -1.66, -1.4, 5.0)), "sash_dark", PELVIS, C_TORSO, 0.05, detail=True)

# ---------------------------------------------------------------------- torso
P("Ronce_Chest", hexa((-1.75, 1.75, -1.15, 1.15, 0), (-2.55, 2.55, -1.45, 1.4, 2.5)), "skin_shadow", TORSO, C_TORSO, 0.1)
P("Ronce_Pecs", hexa((-2.3, 2.3, -1.7, -1.0, 1.75), (-2.45, 2.45, -1.62, -1.0, 3.0)), "skin", TORSO, C_TORSO, 0.1)
P("Ronce_Sternum", box(-0.05, 0.05, -1.74, -1.6, 1.78, 2.98), "skin_shadow", TORSO, C_TORSO, 0, detail=True)
P("Ronce_Abs", hexa((-1.0, 1.0, -1.3, -1.0, 0.0), (-1.2, 1.2, -1.52, -1.2, 1.7)), "skin_pat", TORSO, C_TORSO, 0.07)
P("Ronce_Yoke", hexa((-2.55, 2.55, -1.45, 1.4, 2.5), (-1.6, 1.6, -1.0, 1.2, 3.5)), "skin", TORSO, C_TORSO, 0.1)
P("Ronce_Neck", box(-1.05, 1.05, -0.9, 1.0, 3.3, 3.95), "skin_shadow", TORSO, C_TORSO, 0.08)
P("Ronce_DorsalFin", prism([(1.5, 3.1), (1.5, 1.0), (2.4, 1.3), (3.5, 3.75)], "X", -0.17, 0.17), "skin", TORSO, C_TORSO, 0.06)

# ----------------------------------------------------------------------- coat
P("Ronce_Coat_Back", hexa((-2.2, 2.2, 0.95, 1.72, -1.0), (-2.95, 2.95, 1.1, 1.8, 2.6)), "coat", TORSO, C_COAT, 0.1)
P("Ronce_Coat_YokeBack", hexa((-1.8, 1.8, 0.9, 1.8, 2.6), (-1.35, 1.35, 0.8, 1.55, 3.5)), "coat", TORSO, C_COAT, 0.1)
P("Ronce_Coat_CollarBack", box(-1.9, 1.9, 1.0, 1.62, 3.3, 4.15), "coat", TORSO, C_COAT, 0.1)
P("Ronce_Coat_CollarLining", box(-1.75, 1.75, 0.9, 1.04, 3.4, 4.1), "lining", TORSO, C_COAT, 0.03, 1, detail=True)
for side, s in (("L", 1), ("R", -1)):
    n = f"Ronce_Coat_{side}_"
    P(n + "Front", hexa((s * 1.15, s * 2.3, -1.7, 1.0, -0.3), (s * 1.75, s * 2.95, -1.9, 1.2, 2.6)), "coat", TORSO, C_COAT, 0.1)
    P(n + "Yoke", hexa((s * 1.75, s * 2.95, -1.9, 1.8, 2.6), (s * 1.3, s * 2.4, -1.25, 1.55, 3.5)), "coat", TORSO, C_COAT, 0.1)
    P(n + "Skirt", hexa((s * 1.45, s * 2.6, -1.78, 0.5, -2.3), (s * 1.15, s * 2.3, -1.7, 1.0, -0.3)), "coat", TORSO, C_COAT, 0.1)
    P(n + "SkirtLining", hexa((s * 1.4, s * 1.47, -1.7, 0.4, -2.2), (s * 1.1, s * 1.17, -1.62, 0.9, -0.35)), "lining", TORSO, C_COAT, 0.02, 1, detail=True)
    P(n + "Tail", hexa((s * 0.3, s * 2.7, 1.75, 2.4, -3.4), (s * 0.1, s * 2.3, 0.9, 1.7, -0.3)), "coat", TORSO, C_COAT, 0.1)
    P(n + "TailTip", hexa((s * 0.7, s * 2.95, 2.2, 2.8, -4.2), (s * 0.3, s * 2.7, 1.75, 2.4, -3.4)), "coat", TORSO, C_COAT, 0.1)
    P(n + "TailLining", hexa((s * 0.45, s * 2.55, 1.66, 1.76, -3.3), (s * 0.25, s * 2.15, 0.81, 0.91, -0.45)), "lining", TORSO, C_COAT, 0.02, 1, detail=True)
    P(n + "Lapel", hexa((s * 1.2, s * 1.55, -1.92, -1.74, 0.85), (s * 1.7, s * 2.8, -2.07, -1.86, 2.62)), "lining", TORSO, C_COAT, 0.05)
    P(n + "LapelTop", hexa((s * 1.7, s * 2.8, -2.07, -1.86, 2.6), (s * 1.28, s * 2.2, -1.43, -1.22, 3.56)), "lining", TORSO, C_COAT, 0.05)
    for i, z in enumerate((0.05, 0.5)):
        P(n + f"Button_{i + 1}", box(s * 1.3, s * 1.6, -1.86, -1.7, z - 0.15, z + 0.15), "brass", TORSO, C_COAT, 0.04, 1, detail=True)
P("Ronce_Coat_Emblem_Plate", box(-2.2, -1.7, -2.1, -1.98, 1.72, 2.22), "brass", TORSO, C_COAT, 0.04, 1, rot=(0, D(45), 0), detail=True)
P("Ronce_Coat_Emblem_Gem", box(-2.07, -1.83, -2.15, -2.05, 1.85, 2.09), "sash", TORSO, C_COAT, 0.03, 1, rot=(0, D(45), 0), detail=True)
P("Ronce_Coat_Emblem_Bar", box(-2.5, -1.4, -2.08, -2.0, 1.52, 1.64), "brass", TORSO, C_COAT, 0.03, 1, rot=(0, D(-12), 0), detail=True)

# ----------------------------------------------------------------------- arms
def arm(side, s, c, sh_rot, el_rot):
    n = f"Ronce_Arm_{side}_"
    SH = emp(n + "PIV", TORSO, (s * 3.05, 0, 2.75), sh_rot, c=c)
    P(n + "Shoulder", hexa((-0.95, 0.95, -1.1, 1.1, -0.8), (-0.75, 0.75, -0.9, 0.9, 0.65)), "coat", SH, c, 0.12)
    P(n + "Sleeve", hexa((-0.85, 0.85, -0.95, 0.95, -1.9), (-0.8, 0.8, -0.9, 0.9, -0.7)), "coat", SH, c, 0.08)
    P(n + "Cuff", box(-1.03, 1.03, -1.13, 1.13, -2.35, -1.7), "lining", SH, c, 0.1)
    P(n + "CuffBand", box(-1.07, 1.07, -1.17, 1.17, -1.86, -1.72), "brass", SH, c, 0.03, 1, detail=True)
    EL = emp(f"Ronce_Elbow_{side}_PIV", SH, (0, 0, -2.0), el_rot, c=c)
    P(n + "Forearm", hexa((-0.85, 0.85, -0.9, 0.9, -1.25), (-0.62, 0.62, -0.7, 0.7, 0.1)), "skin_pat", EL, c, 0.09)
    P(n + "Fist", hexa((-1.0, 1.0, -1.05, 1.0, -3.0), (-1.05, 1.05, -1.1, 1.0, -1.15)), "skin", EL, c, 0.12)
    P(n + "Fingers", box(-1.08, 1.08, -1.27, -0.35, -3.06, -2.12), "skin", EL, c, 0.1)
    P(n + "KnuckleLine", box(-1.085, 1.085, -1.285, -1.2, -2.63, -2.55), "skin_shadow", EL, c, 0, detail=True)
    for i, x in enumerate((-0.54, 0.0, 0.54)):
        P(n + f"FingerGap_{i + 1}", box(x - 0.04, x + 0.04, -1.285, -1.2, -3.0, -2.2), "skin_shadow", EL, c, 0, detail=True)
    P(n + "Thumb", box(-s * -0.35, -s * 1.3, -1.52, -0.95, -2.2, -1.5), "skin", EL, c, 0.1)


arm("R", -1, C_ARMR, (D(5), D(9), 0), (D(-24), 0, 0))
arm("L", 1, C_ARML, (D(-38), D(-16), 0), (D(-48), 0, D(-10)))

# ----------------------------------------------------------------------- head
P("Ronce_Head_Jaw", hexa((-1.6, 1.6, -2.75, 1.1, 0), (-1.95, 1.95, -3.1, 1.2, 1.0)), "skin_pat", HEAD, C_HEAD, 0.12)
P("Ronce_Head_Chin", hexa((-0.9, 0.9, -2.95, -2.3, -0.15), (-1.1, 1.1, -3.25, -2.5, 0.55)), "skin", HEAD, C_HEAD, 0.1)
P("Ronce_Head_MouthCavity", box(-1.82, 1.82, -2.62, 0.2, 0.9, 1.8), "mouth", HEAD, C_HEAD, 0)
P("Ronce_Head_Cheeks", box(-1.93, 1.93, -0.7, 1.5, 0.9, 2.15), "skin", HEAD, C_HEAD, 0.08)
P("Ronce_Head_Muzzle", hexa((-1.9, 1.9, -2.7, 0.9, 1.75), (-1.85, 1.85, -2.3, 0.9, 2.2)), "skin", HEAD, C_HEAD, 0.1)
P("Ronce_Head_Cranium", hexa((-1.9, 1.9, -1.95, 1.6, 2.1), (-1.7, 1.7, -1.7, 1.5, 3.35)), "skin", HEAD, C_HEAD, 0.1)
P("Ronce_Head_NoseRoot", hexa((-0.72, 0.72, -2.6, -1.8, 1.8), (-0.5, 0.5, -2.25, -1.75, 2.75)), "skin", HEAD, C_HEAD, 0.08)

# saw nose: four stepped sections, serrated on both edges
NS = [(0.68, 0.3, -1.1, -0.26, 0.38), (0.55, -1.1, -2.2, -0.2, 0.28), (0.42, -2.2, -3.2, -0.15, 0.2), (0.3, -3.2, -4.0, -0.1, 0.13)]
for i, (hw, y1, y0, z0, z1) in enumerate(NS):
    P(f"Ronce_Nose_Step_{i + 1}", box(-hw, hw, y0, y1, z0, z1), "skin", NOSE, C_HEAD, 0.06)
    zc = (z0 + z1) / 2
    for s in (1, -1):
        for k in range(2):
            ya = y1 - 0.08 - k * (y1 - y0) / 2
            d = 0.46 - i * 0.04
            tri = [(s * (hw - 0.2), ya), (s * (hw - 0.2), ya - d), (s * (hw + d * 0.95), ya - d * 0.75)]
            P(f"Ronce_Nose_Saw_{i + 1}{'LR'[s < 0]}{k + 1}", prism(tri, "Z", zc - 0.2, zc - 0.02), "skin_shadow", NOSE, C_HEAD, 0.03, 1,
              rot=(0, s * D(30), 0), detail=True)

# grin: dark cavity, corner curl, two staggered rows of teeth
for side, s in (("L", 1), ("R", -1)):
    P(f"Ronce_Head_GrinCorner_{side}", prism([(-2.0, 1.78), (-0.68, 1.78), (-0.68, 2.5), (-0.95, 2.5)], "X", s * 1.8, s * 1.96), "mouth", HEAD, C_HEAD, 0, detail=True)
UP_H = [0.5, 0.42, 0.52, 0.44, 0.52, 0.42, 0.5]
for i, h in enumerate(UP_H):
    x = -1.5 + i * 0.5
    w = 0.44 if i % 2 else 0.48
    P(f"Ronce_Tooth_Up_{i + 1}", prism([(x - w / 2, 1.8), (x + w / 2, 1.8), (x, 1.8 - h)], "Y", -2.74, -2.48), "teeth", HEAD, C_HEAD, 0.025, 1, detail=True)
LO_H = [0.44, 0.5, 0.42, 0.42, 0.5, 0.44]
for i, h in enumerate(LO_H):
    x = -1.25 + i * 0.5
    w = 0.5 if i % 2 else 0.46
    P(f"Ronce_Tooth_Lo_{i + 1}", prism([(x - w / 2, 0.96), (x + w / 2, 0.96), (x, 0.96 + h)], "Y", -3.11, -2.85), "teeth", HEAD, C_HEAD, 0.025, 1, detail=True)
for side, s in (("L", 1), ("R", -1)):
    for i, y in enumerate((-2.2, -1.68, -1.16)):
        P(f"Ronce_Tooth_UpSide_{side}{i + 1}", prism([(y - 0.22, 1.8), (y + 0.22, 1.8), (y, 1.36 + 0.04 * i)], "X", s * 1.66, s * 1.91), "teeth", HEAD, C_HEAD, 0.025, 1, detail=True)
    for i, y in enumerate((-2.44, -1.94, -1.42, -0.95)):
        P(f"Ronce_Tooth_LoSide_{side}{i + 1}", prism([(y - 0.22, 0.96), (y + 0.22, 0.96), (y, 1.4 - 0.03 * i)], "X", s * 1.7, s * 1.96), "teeth", HEAD, C_HEAD, 0.025, 1, detail=True)

# eyes under heavy angled brows, fin ears
for side, s in (("L", 1), ("R", -1)):
    n = f"Ronce_Head_{side}_"
    P(n + "Socket", box(s * 0.38, s * 1.72, -2.0, -1.7, 2.2, 2.8), "skin_shadow", HEAD, C_HEAD, 0.02, 1, detail=True)
    P(n + "Eye", box(s * 0.5, s * 1.62, -2.05, -1.8, 2.26, 2.72), "eye", HEAD, C_HEAD, 0.015, 1, detail=True)
    cx = s * 1.06 - 0.14
    P(n + "Pupil", box(cx - 0.21, cx + 0.21, -2.09, -1.9, 2.26, 2.72), "pupil", HEAD, C_HEAD, 0, detail=True)
    P(n + "Lid", box(s * 0.44, s * 1.68, -2.13, -1.8, 2.6, 2.76), "skin_shadow", HEAD, C_HEAD, 0.02, 1, detail=True)
    P(n + "Brow", box(s * 0.25, s * 1.9, -2.34, -1.7, 2.78, 3.16), "skin", HEAD, C_HEAD, 0.07, rot=(0, -s * D(12), 0))
    ear = [(s * 1.75, 1.0), (s * 3.05, 1.25), (s * 2.7, 1.75), (s * 3.3, 2.2), (s * 2.8, 2.5), (s * 2.95, 3.05), (s * 1.75, 2.6)]
    P(n + "FinEar", prism(ear, "Y", -0.35, -0.07), "skin", HEAD, C_HEAD, 0.05, rot=(0, 0, s * D(28)))
    inner = [(s * 1.95, 1.3), (s * 2.7, 1.45), (s * 2.5, 1.8), (s * 2.9, 2.2), (s * 2.55, 2.45), (s * 2.6, 2.75), (s * 1.95, 2.4)]
    P(n + "FinEarInner", prism(inner, "Y", -0.4, -0.3), "skin_shadow", HEAD, C_HEAD, 0.01, 1, rot=(0, 0, s * D(28)), detail=True)
    P(n + "HairTemple", box(s * 1.72, s * 1.97, -0.75, 1.6, 2.35, 3.3), "hair", HEAD, C_HEAD, 0.05)

# hair: plain cap, back mass, overlapping two-segment locks swept out and back
P("Ronce_Hair_Cap", hexa((-1.88, 1.88, -1.8, 1.9, 3.2), (-1.5, 1.5, -1.2, 1.7, 3.55)), "hair", HEAD, C_HEAD, 0.1)
P("Ronce_Hair_Back", hexa((-2.0, 2.0, 1.4, 2.5, 1.0), (-1.8, 1.8, 1.3, 2.2, 3.5)), "hair", HEAD, C_HEAD, 0.1)


def lock(name, base, rot, l1, w, t, bend, l2):
    a = P(name + "_A", hexa((-w / 2, w / 2, -t / 2, t / 2, 0), (-w * 0.4, w * 0.4, -t * 0.4, t * 0.4, l1)),
          "hair", HEAD, C_HEAD, 0.07, origin=base, rot=rot)
    P(name + "_B", hexa((-w * 0.42, w * 0.42, -t * 0.42, t * 0.42, 0), (-w * 0.12, w * 0.12, -t * 0.15, t * 0.15, l2)),
      "hair", a, C_HEAD, 0.05, origin=(0, 0, l1 * 0.88), rot=bend)


for side, s in (("L", 1), ("R", -1)):
    lock(f"Ronce_Hair_Lock_{side}1", (s * 1.5, 0.9, 2.9), (0, s * D(88), s * D(30)), 1.5, 0.95, 0.6, (0, s * D(30), 0), 1.1)
    lock(f"Ronce_Hair_Lock_{side}2", (s * 1.6, 1.5, 2.4), (0, s * D(100), s * D(48)), 1.6, 1.0, 0.6, (0, s * D(28), 0), 1.2)
    lock(f"Ronce_Hair_Lock_{side}3", (s * 1.5, 2.0, 1.6), (0, s * D(118), s * D(62)), 1.3, 0.9, 0.55, (0, s * D(25), 0), 1.0)
    lock(f"Ronce_Hair_Lock_{side}4", (s * 0.85, 2.2, 2.8), (D(-104), 0, s * D(14)), 1.4, 1.0, 0.6, (D(-28), 0, 0), 1.1)
P("Ronce_Hair_Peak", prism([(-0.75, 3.3), (0.75, 3.3), (0, 2.95)], "Y", -1.92, -1.6), "hair", HEAD, C_HEAD, 0.04, 1)
lock("Ronce_Hair_Lock_C", (0, 2.3, 2.0), (D(-128), 0, 0), 1.6, 1.1, 0.6, (D(-22), 0, 0), 1.2)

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


pres_mesh("Plinth_Base", prism(octagon(6.4), "Z", -0.7, -0.14), "plinth", 0.08)
pres_mesh("Plinth_Top", prism(octagon(6.05), "Z", -0.14, 0.0), "plinth_top", 0.04)
AV = [("Legs", (-0.98, 0.98, -0.5, 0.5, 0, 2)), ("Torso", (-1, 1, -0.5, 0.5, 2, 4)), ("ArmL", (1.02, 2, -0.5, 0.5, 2, 4)),
      ("ArmR", (-2, -1.02, -0.5, 0.5, 2, 4)), ("Head", (-0.6, 0.6, -0.6, 0.6, 4, 5))]
AVATAR = []
for n, b in AV:
    o = pres_mesh("ScaleAvatar_5stud_" + n, box(*b), "avatar", 0.06)
    o.location = (-7.6, -1.0, 0)
    AVATAR.append(o)
o = pres_mesh("ScaleAvatar_Pad", prism(octagon(1.9), "Z", -0.7, 0.0), "plinth", 0.05)
o.location = (-7.6, -1.0, 0)
AVATAR.append(o)


def light(name, kind, az, el, energy, color, angle=None):
    ld = bpy.data.lights.new(name, kind)
    ld.energy = energy
    ld.color = color
    if angle is not None:
        ld.angle = D(angle)
    ob = bpy.data.objects.new(name, ld)
    C_PRES.objects.link(ob)
    d = Vector((-math.sin(D(az)) * math.cos(D(el)), -math.cos(D(az)) * math.cos(D(el)), math.sin(D(el))))
    ob.location = d * 30 + Vector((0, 0, 6))
    ob.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return ob


light("Key_AboveLeft", "SUN", 78, 48, 3.4, (1.0, 0.97, 0.93), 18)
light("Fill_Front", "SUN", -25, 12, 0.55, (0.8, 0.84, 1.0), 40)
light("Rim_Warm", "SUN", 158, 28, 4.5, (1.0, 0.72, 0.45), 4)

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
bg_amb.inputs[0].default_value = (0.36, 0.33, 0.42, 1)
bg_amb.inputs[1].default_value = 0.55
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
    d = Vector((-math.sin(D(az)) * math.cos(D(el)), -math.cos(D(az)) * math.cos(D(el)), math.sin(D(el))))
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


CAM_HERO = camera("CAM_Hero_ThreeQuarter", (0.5, -1.0, 5.9), 39, 10, 16.0, 180)
CAM_SIDE = camera("CAM_Profile_Check", (0, -0.9, 6.0), 90, 0, 15.5)
CAM_FACE = camera("CAM_Face_CloseUp", (0.3, -2.4, 10.1), 36, 4, 7.2, 180)
CAM_BLOCK = camera("CAM_Blockout_Scale", (-0.9, -1.0, 5.9), 39, 10, 17.2, 180)
CAM_BACK = camera("CAM_Back_Check", (0, 0.5, 5.9), 215, 12, 16.0, 180)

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


lo, hi = bounds(PARTS)
TORSO.location.z += 12.0 - (hi.z - lo.z)
bpy.context.view_layer.update()
lo, hi = bounds(PARTS)
report = {
    "torso_pivot_z": round(TORSO.location.z, 4),
    "stage": STAGE, "parts": len(PARTS),
    "tris": sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in PARTS),
    "min": [round(v, 4) for v in lo], "max": [round(v, 4) for v in hi],
    "height_soles_to_crown": round(hi.z - lo.z, 4),
    "sole_L_min_z": round(bounds([bpy.data.objects["Ronce_Leg_L_Sole"]])[0].z, 5),
    "sole_R_min_z": round(bounds([bpy.data.objects["Ronce_Leg_R_Sole"]])[0].z, 5),
    "head_height": round(bounds([o for o in PARTS if o.name.startswith(("Ronce_Head", "Ronce_Hair_Cap"))])[1].z
                         - bounds([bpy.data.objects["Ronce_Head_Jaw"]])[0].z, 3),
    "shoulder_width": round(bounds([o for o in PARTS if "Shoulder" in o.name])[1].x - bounds([o for o in PARTS if "Shoulder" in o.name])[0].x, 3),
    "jaw_width": round(bounds([bpy.data.objects["Ronce_Head_Jaw"]])[1].x - bounds([bpy.data.objects["Ronce_Head_Jaw"]])[0].x, 3),
    "hip_width": round(bounds([bpy.data.objects["Ronce_Pelvis"]])[1].x - bounds([bpy.data.objects["Ronce_Pelvis"]])[0].x, 3),
    "nose_tip_y": round(bounds([o for o in PARTS if "Nose_Step" in o.name])[0].y, 3),
    "jaw_front_y": round(bounds([bpy.data.objects["Ronce_Head_Chin"]])[0].y, 3),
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
scene.render.line_thickness = 1.7
vl = bpy.context.view_layer
fs = vl.freestyle_settings
ls = fs.linesets[0] if len(fs.linesets) else fs.linesets.new("Contour")
ls.select_silhouette = True
ls.select_border = True
ls.select_crease = False
ls.select_external_contour = True
if ls.linestyle is None:
    ls.linestyle = bpy.data.linestyles.new("Ronce_Contour")
ls.linestyle.color = (0.07, 0.045, 0.085)
ls.linestyle.thickness = 1.7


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
    render(CAM_SIDE, "01_blockout_side.png", 800, 1000)
    render(CAM_BLOCK, "01_blockout_thumb.png", 160, 160, True)
else:
    render(CAM_HERO, "02_hero.png", 1200, 1500)
    render(CAM_SIDE, "03_side.png", 1200, 1500)
    render(CAM_FACE, "04_face.png", 1200, 1200)
    render(CAM_BACK, "05_back.png", 900, 1125)
    render(CAM_HERO, "02_hero_thumb.png", 128, 160)
    # delivery
    for o in AVATAR:
        o.hide_render = True
    scene.camera = CAM_HERO
    scene.render.resolution_x, scene.render.resolution_y = 1200, 1500
    scene.render.filepath = "//renders/"
    for o in bpy.data.objects:
        o.select_set(False)
    for o in C_ROOT.all_objects:
        o.select_set(True)
    glb = os.path.join(OUT, "Ronce_Zone01.glb")
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_cameras=False, export_lights=False)
    for o in bpy.data.objects:
        o.select_set(False)
    report["glb_bytes"] = os.path.getsize(glb)

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "Ronce_Zone01.blend" if not BLOCKOUT else "Ronce_Zone01_blockout.blend"))
with open(os.path.join(OUT, f"report_{STAGE}.json"), "w") as fh:
    json.dump(report, fh, indent=1)
print("RONCE_REPORT " + json.dumps(report))
