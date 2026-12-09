"""Souverain des Dunes: idle, walk and 4 sand attacks with red ground telegraphs.

blender --background --python anim_souverain.py
Reads Souverain_des_Dunes_V2.blend, writes Souverain_des_Dunes_V2_Attacks.blend / .glb,
attacks.json and attack_frames/.
"""
import bpy, math, os, json
from mathutils import Vector

D = math.radians
HERE = os.path.dirname(os.path.abspath(__file__))
FRAMES = os.path.join(HERE, "attack_frames")
os.makedirs(FRAMES, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, "Souverain_des_Dunes_V2.blend"))
scene = bpy.context.scene
C_ROOT = bpy.data.collections["Souverain_des_Dunes"]
C_PRES = bpy.data.collections["Presentation"]
FPS = 24
scene.render.fps = FPS
for o in C_PRES.objects:
    if o.name.startswith(("Plinth", "ScaleAvatar")):
        o.hide_render = True
        o.hide_viewport = True


def hex_lin(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c]


def mat_emit(name, col, strength, alpha):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs[0].default_value = hex_lin(col) + [1]
    em.inputs[1].default_value = strength
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    mx = nt.nodes.new("ShaderNodeMixShader")
    mx.inputs[0].default_value = alpha
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(tr.outputs[0], mx.inputs[1])
    nt.links.new(em.outputs[0], mx.inputs[2])
    nt.links.new(mx.outputs[0], out.inputs[0])
    return m


def mat_flat(name, col, rough=0.9):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = hex_lin(col) + [1]
    b.inputs["Roughness"].default_value = rough
    return m


M_OUT = mat_emit("Tele_Outline", "#7A0F12", 1.0, 0.9)
M_FILL = mat_emit("Tele_Fill", "#E3262B", 1.5, 0.62)
M_FLASH = mat_emit("Tele_Flash", "#FF2A1E", 2.1, 0.92)
M_FLOOR = mat_flat("Arena_Floor", "#B89468")
M_RING = mat_flat("Arena_Ring", "#9C7A52")
M_SAND = mat_flat("Sand_FX", "#E8C77E", 1.0)
M_SAND_D = mat_flat("Sand_FX_Dark", "#C59A52", 1.0)


def poly_obj(name, verts, faces, mat, loc=(0, 0, 0), coll=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    (coll or C_PRES).objects.link(ob)
    ob.location = loc
    return ob


def sector(name, r_in, r_out, a0, a1, z, mat, center=(0, 0), coll=None):
    n = max(12, int(abs(a1 - a0) / 5))
    ang = [D(a0 + (a1 - a0) * i / n) for i in range(n + 1)]
    if r_in <= 0.001:
        v = [(0, 0, z)] + [(r_out * math.cos(a), r_out * math.sin(a), z) for a in ang]
        f = [(0, i + 1, i + 2) for i in range(n)]
    else:
        v = [(r_out * math.cos(a), r_out * math.sin(a), z) for a in ang] + \
            [(r_in * math.cos(a), r_in * math.sin(a), z) for a in ang]
        f = [(i, i + 1, n + 2 + i, n + 1 + i) for i in range(n)]
    return poly_obj(name, v, f, mat, (center[0], center[1], 0), coll)


def arc_wall(name, r_in, r_out, a0, a1, h, mat, coll, step=12):
    """A standing wall of sand along an arc; jagged top."""
    n = max(4, int(abs(a1 - a0) / step))
    v, f = [], []
    for i in range(n + 1):
        a = D(a0 + (a1 - a0) * i / n)
        top = h * (1.0 if i % 2 else 0.62)
        for r, z in ((r_in, 0), (r_out, 0), (r_out, top), (r_in, top)):
            v.append((r * math.cos(a), r * math.sin(a), z))
    for i in range(n):
        b, c = i * 4, (i + 1) * 4
        f += [(b + k, c + k, c + (k + 1) % 4, b + (k + 1) % 4) for k in range(4)]
    if abs(a1 - a0) < 359:
        f += [(0, 1, 2, 3), (n * 4, n * 4 + 1, n * 4 + 2, n * 4 + 3)]
    return poly_obj(name, v, f, mat, (0, 0, 0), coll)


def spike(name, r, h, mat, coll, sides=8):
    v = [(r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides), 0) for i in range(sides)]
    v += [(r * 0.55 * math.cos(2 * math.pi * (i + 0.5) / sides), r * 0.55 * math.sin(2 * math.pi * (i + 0.5) / sides), h * (0.7 if i % 2 else 1.0)) for i in range(sides)]
    f = [tuple(range(sides))[::-1], tuple(range(sides, 2 * sides))]
    f += [(i, (i + 1) % sides, sides + i) for i in range(sides)] + [((i + 1) % sides, sides + (i + 1) % sides, sides + i) for i in range(sides)]
    return poly_obj(name, v, f, mat, (0, 0, 0), coll)


def octagon(r):
    return [(r * math.cos(D(22.5 + 45 * i)), r * math.sin(D(22.5 + 45 * i))) for i in range(8)]


oc = octagon(27)
v = [(x, y, 0.0) for x, y in oc] + [(x, y, -0.6) for x, y in oc]
f = [tuple(range(8)), tuple(range(8, 16))[::-1]] + [(i, (i + 1) % 8, 8 + (i + 1) % 8, 8 + i) for i in range(8)]
poly_obj("Arena_Floor", v, f, M_FLOOR)
for r in (5, 10, 15, 20):
    sector(f"Arena_Ring_{r}", r - 0.06, r + 0.06, 0, 360, 0.004, M_RING)

# --------------------------------------------------------------- character rig
N = "Souverain_"
TORSO = bpy.data.objects[N + "Torso_PIV"]
bpy.context.view_layer.update()


def pivot(name, parent, loc, coll_name):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = 0.5
    bpy.data.collections[coll_name].objects.link(e)
    e.parent = parent
    e.location = loc
    return e


SR, ER = Vector((-1.85, -0.4, 2.6)), Vector((-2.3, -1.45, 0.75))
SL, EL = Vector((1.85, -0.4, 2.6)), Vector((2.65, -1.55, 0.95))
ARM_R = pivot(N + "Arm_R_PIV", TORSO, SR, "Souverain_Arm_R")
ELB_R = pivot(N + "Elbow_R_PIV", ARM_R, ER - SR, "Souverain_Arm_R")
ARM_L = pivot(N + "Arm_L_PIV", TORSO, SL, "Souverain_Arm_L_Hook")
ELB_L = pivot(N + "Elbow_L_PIV", ARM_L, EL - SL, "Souverain_Arm_L_Hook")
bpy.context.view_layer.update()


def adopt(ob, parent):
    mw = ob.matrix_world.copy()
    ob.parent = parent
    ob.matrix_parent_inverse = parent.matrix_world.inverted()
    ob.matrix_world = mw


for ob in list(C_ROOT.all_objects):
    if ob.type != "MESH":
        continue
    if ob.name == N + "Arm_R_Upper":
        adopt(ob, ARM_R)
    elif ob.name.startswith(N + "Arm_R_"):
        adopt(ob, ELB_R)
    elif ob.name == N + "Arm_L_Upper":
        adopt(ob, ARM_L)
    elif ob.name.startswith((N + "Arm_L_", N + "Hook_")):
        adopt(ob, ELB_L)
bpy.context.view_layer.update()

NAMES = {
    "root": "Souverain_des_Dunes_Root", "torso": N + "Torso_PIV", "head": N + "Head_PIV",
    "arm_R": N + "Arm_R_PIV", "elbow_R": N + "Elbow_R_PIV", "arm_L": N + "Arm_L_PIV", "elbow_L": N + "Elbow_L_PIV",
    "leg_L": N + "Leg_L_PIV", "leg_R": N + "Leg_R_PIV",
    "sleeve_L": N + "Coat_L_Sleeve_PIV", "sleeve_R": N + "Coat_R_Sleeve_PIV",
}
OBJ = {k: bpy.data.objects[v] for k, v in NAMES.items()}
NROT = {k: tuple(o.rotation_euler) for k, o in OBJ.items()}
NLOC = {k: tuple(o.location) for k, o in OBJ.items()}
HIP_H = 5.5


def Dl(x, y=0.0, z=0.0):
    return ("d", (x, y, z))


def Leg(theta, lift=0.0):
    return ("leg", theta, lift)


def P(**kw):
    return kw


def R(z=0.0, s=(1, 1, 1), x=0.0, y=0.0, rz=0.0):
    return (x, y, z) + tuple(s) + (rz,)


CLIPS = {}

# 1. LAME DES DUNES - the hook cuts the air and throws a crescent of sand: a cone in front of him
a = {}
a[1] = ({}, R())
a[12] = (P(torso=Dl(-4, 0, -24), head=Dl(0, 0, 18), arm_L=Dl(-40, 0, 46), elbow_L=Dl(0, 0, 30), arm_R=Dl(10, 8, 0)), R(s=(1.02, 1.02, 0.97)))
a[30] = (P(torso=Dl(-8, 0, -38), head=Dl(0, 0, 30), arm_L=Dl(-72, 0, 58), elbow_L=Dl(-10, 0, 40), arm_R=Dl(16, 12, 0)), R(s=(1.03, 1.03, 0.95)))
a[36] = (P(torso=Dl(10, 0, 30), head=Dl(4, 0, -20), arm_L=Dl(-58, 0, -48), elbow_L=Dl(0, 0, -30), arm_R=Dl(-20, 14, 0)), R(s=(0.98, 0.98, 1.03)))
a[40] = (P(torso=Dl(12, 0, 40), head=Dl(4, 0, -28), arm_L=Dl(-46, 0, -62), elbow_L=Dl(0, 0, -36), arm_R=Dl(-24, 14, 0)), R())
a[56] = (P(torso=Dl(4, 0, 16), head=Dl(0, 0, -10), arm_L=Dl(-16, 0, -20), elbow_L=Dl(0, 0, -10)), R())
a[72] = ({}, R())
CLIPS["lame_des_dunes"] = dict(
    frames=a, end=72, loop=False, cam=((0, -6.5, 5.0), 40), keys=[1, 12, 30, 36, 40, 44, 56, 72],
    teles=[dict(kind="cone", r=14.0, half=50, appear=1, hit=(36, 40))],
    fx=[dict(kind="wave", a0=-140, a1=-40, r0=2.5, r1=14.0, h=3.2, f0=36, f1=46)])

# 2. SABLES MOUVANTS - he plants the hook in the floor; three pits open in turn and burst
PITS = [((0.0, -11.0), 16, 46), ((8.0, -7.0), 24, 54), ((-8.0, -7.0), 32, 62)]
b = {}
b[1] = ({}, R())
b[10] = (P(torso=Dl(-10, 0, 8), head=Dl(-6), arm_L=Dl(-118, 0, -20), elbow_L=Dl(-20), arm_R=Dl(14, 10, 0)), R(s=(0.98, 0.98, 1.04)))
b[16] = (P(torso=Dl(40, 0, 14), head=Dl(-22), arm_L=Dl(-6, 0, -30), elbow_L=Dl(58, 0, 0), arm_R=Dl(-30, 16, 0), bob=-0.9,
           leg_L=Leg(14), leg_R=Leg(-10)), R(s=(1.04, 1.04, 0.95)))
b[40] = (P(torso=Dl(43, 0, 12), head=Dl(-26), arm_L=Dl(-4, 0, -30), elbow_L=Dl(60, 0, 0), arm_R=Dl(-34, 18, 0), bob=-1.0,
           leg_L=Leg(14), leg_R=Leg(-10)), R(s=(1.05, 1.05, 0.94)))
b[62] = (P(torso=Dl(40, 0, 14), head=Dl(-22), arm_L=Dl(-6, 0, -30), elbow_L=Dl(58, 0, 0), arm_R=Dl(-30, 16, 0), bob=-0.9,
           leg_L=Leg(14), leg_R=Leg(-10)), R(s=(1.04, 1.04, 0.95)))
b[74] = (P(torso=Dl(10, 0, 4), head=Dl(-6), arm_L=Dl(-30, 0, -10), elbow_L=Dl(10)), R())
b[84] = ({}, R())
CLIPS["sables_mouvants"] = dict(
    frames=b, end=84, loop=False, cam=((0, -6.0, 5.0), 40), keys=[1, 10, 16, 32, 46, 54, 62, 84],
    teles=[dict(kind="cercle", center=c, r=3.6, appear=ap, hit=(h, h + 3)) for c, ap, h in PITS],
    fx=[dict(kind="geyser", center=c, r=3.0, h=9.0, f0=h, f1=h + 10) for c, ap, h in PITS])

# 3. PLONGEE - he sinks into the sand; a ripple hunts the player, stops, and he bursts out under it
LX, LY, DEEP = 4.0, -10.0, -14.0
c = {}
c[1] = ({}, R())
c[8] = (P(torso=Dl(16), head=Dl(-10), arm_L=Dl(-14, 0, 0), elbow_L=Dl(-24, 0, 0), arm_R=Dl(-40, -30, 0)), R(s=(1.05, 1.05, 0.9)))
c[15] = (P(torso=Dl(10), head=Dl(-6), arm_L=Dl(-14, 0, 0), elbow_L=Dl(-24, 0, 0), arm_R=Dl(-40, -30, 0)), R(z=DEEP, s=(0.9, 0.9, 1.05), rz=200))
c[22] = (P(), R(x=0, y=0, z=DEEP, rz=360))
c[50] = (P(), R(x=LX, y=LY, z=DEEP, rz=360))
c[60] = (P(arm_L=Dl(-150, 0, -10), elbow_L=Dl(-20), arm_R=Dl(-20, 20, 0), torso=Dl(-8)), R(x=LX, y=LY, z=DEEP, rz=360))
c[64] = (P(arm_L=Dl(-158, 0, -10), elbow_L=Dl(-20), arm_R=Dl(-10, 26, 0), torso=Dl(-10), head=Dl(-8)), R(x=LX, y=LY, z=2.2, s=(0.95, 0.95, 1.08), rz=360))
c[69] = (P(arm_L=Dl(-60, 0, -10), arm_R=Dl(-10, 20, 0), torso=Dl(12), leg_L=Leg(10), leg_R=Leg(-8)), R(x=LX, y=LY, z=0, s=(1.06, 1.06, 0.9), rz=360))
c[80] = (P(torso=Dl(4)), R(x=LX, y=LY, rz=360))
c[96] = ({}, R(x=LX, y=LY, rz=360))
CLIPS["plongee"] = dict(
    frames=c, end=96, loop=False, cam=((2.0, -5.0, 5.0), 38), keys=[1, 8, 16, 24, 40, 56, 64, 69],
    teles=[dict(kind="cercle", center=(0, 0), r=5.0, appear=20, hit=(62, 66), move=((0, 0), (LX, LY), 22, 50))],
    fx=[dict(kind="mound", start=(0, 0), end=(LX, LY), r=2.7, h=1.7, f0=14, f1=50, off=62),
        dict(kind="geyser", center=(LX, LY), r=4.2, h=8.0, f0=62, f1=72),
        dict(kind="geyser", center=(0, 0), r=2.4, h=3.0, f0=12, f1=24)])

# 4. OEIL DU CYCLONE - he spins his coat into a sandstorm: the whole arena burns, only the eye around him is safe
EYE = 6.5
d = {}
spread = dict(arm_R=Dl(0, 72, 0), elbow_R=Dl(0, 14, 0), arm_L=Dl(0, -46, 0), elbow_L=Dl(0, 0, -10), sleeve_L=Dl(0, -40, 0), sleeve_R=Dl(0, 40, 0))
d[1] = ({}, R())
d[14] = (P(torso=Dl(-8), head=Dl(-10), **spread), R(s=(0.98, 0.98, 1.04)))
d[40] = (P(torso=Dl(-10), head=Dl(-12), **spread), R(s=(0.98, 0.98, 1.05), rz=360))
d[66] = (P(torso=Dl(-10), head=Dl(-12), **spread), R(s=(0.98, 0.98, 1.05), rz=1440))
d[80] = (P(torso=Dl(6), head=Dl(4), arm_R=Dl(0, 20, 0), arm_L=Dl(0, -12, 0), sleeve_L=Dl(0, -10, 0), sleeve_R=Dl(0, 10, 0)), R(s=(1.02, 1.02, 0.97), rz=1800))
d[96] = ({}, R(rz=1800))
CLIPS["oeil_du_cyclone"] = dict(
    frames=d, end=96, loop=False, cam=((0, -1.0, 5.0), 56), keys=[1, 14, 28, 40, 46, 56, 66, 96],
    teles=[dict(kind="anneau", r_in=EYE, r_out=25.5, appear=1, hit=(44, 66))],
    fx=[dict(kind="storm", r=EYE, h=6.0, f0=40, f1=68)])

# 5. ARRET - idle loop: he studies the hook, breathes slowly
i = {}
# the hook arm hangs beside the coat: forearm down and a little forward, the hook turns down and forward
ARM_IDLE = dict(arm_L=Dl(-22, 0, 8), elbow_L=Dl(-38, 0, -70))
i[1] = (dict(ARM_IDLE), R())
i[13] = (P(torso=Dl(-1.2), head=Dl(1.5, 0, 3), arm_R=Dl(0, 2, 0), sleeve_L=Dl(1), sleeve_R=Dl(1), arm_L=Dl(-24, 0, 8), elbow_L=Dl(-42, 0, -70)), R(s=(1.006, 1.01, 1.01)))
i[25] = (P(torso=Dl(-2, 0, 1.5), head=Dl(2.5, 0, 6), arm_R=Dl(1, 3, 0), sleeve_L=Dl(2), sleeve_R=Dl(2), arm_L=Dl(-20, 0, 8), elbow_L=Dl(-36, 0, -70)), R(s=(1.01, 1.016, 1.016)))
i[37] = (P(torso=Dl(-1, 0, 1), head=Dl(1, 0, 3), arm_R=Dl(0, 2, 0), sleeve_L=Dl(1), sleeve_R=Dl(1), arm_L=Dl(-23, 0, 8), elbow_L=Dl(-40, 0, -70)), R(s=(1.004, 1.006, 1.006)))
i[49] = (dict(ARM_IDLE), R())
CLIPS["arret"] = dict(frames=i, end=48, loop=True, cam=((0, -1.0, 5.6), 24), keys=[1, 7, 13, 19, 25, 31, 37, 43], teles=[], fx=[])

# 6. MARCHE - slow, unhurried walk in place; the hook arm stays still, the coat sleeves sway
w = {}


def step(lt, ll, rt, rl, tw, bob, ar, sl):
    return P(leg_L=Leg(lt, ll), leg_R=Leg(rt, rl), torso=Dl(2, 0, tw), head=Dl(-1, 0, -tw * 0.8), bob=bob,
             arm_R=Dl(ar, 4, 0), elbow_R=Dl(-8), arm_L=Dl(-22, 0, 8 - tw * 0.4), elbow_L=Dl(-38, 0, -70), sleeve_L=Dl(sl), sleeve_R=Dl(-sl))


w[1] = (step(13, 0, -13, 0, -5, -0.08, -16, 9), R())
w[11] = (step(0, 0, 0, 0.6, 0, 0.1, 0, 0), R())
w[21] = (step(-13, 0, 13, 0, 5, -0.08, 16, -9), R())
w[31] = (step(0, 0.6, 0, 0, 0, 0.1, 0, 0), R())
w[41] = (step(13, 0, -13, 0, -5, -0.08, -16, 9), R())
CLIPS["marche"] = dict(frames=w, end=40, loop=True, cam=((0, -1.0, 5.6), 24), keys=[1, 6, 11, 16, 21, 26, 31, 36], teles=[], fx=[])


# ------------------------------------------------------------- telegraphs + fx
def vis(ob, spans):
    ob.hide_render = True
    ob.keyframe_insert("hide_render", frame=0)
    for on, off in spans:
        ob.hide_render = False
        ob.keyframe_insert("hide_render", frame=on)
        ob.hide_render = True
        ob.keyframe_insert("hide_render", frame=off)


def key(ob, prop, frame, value):
    setattr(ob, prop, value)
    ob.keyframe_insert(prop, frame=frame)


for name, clip in CLIPS.items():
    if not clip["teles"] and not clip["fx"]:
        continue
    tc = bpy.data.collections.new("Tele_" + name)
    C_PRES.children.link(tc)
    for k, t in enumerate(clip["teles"]):
        n = f"Tele_{name}_{k + 1}"
        if t["kind"] == "cercle":
            shp = lambda nm, grow, z, m: sector(nm, 0, t["r"] + grow, 0, 360, z, m, t["center"], tc)
        elif t["kind"] == "cone":
            shp = lambda nm, grow, z, m: sector(nm, 0, t["r"] + grow, -90 - t["half"] - grow, -90 + t["half"] + grow, z, m, (0, 0), tc)
        else:
            shp = lambda nm, grow, z, m: sector(nm, t["r_in"] - grow, t["r_out"] + grow, 0, 360, z, m, (0, 0), tc)
        o_out, o_fill, o_flash = shp(n + "_Outline", 0.3, 0.012, M_OUT), shp(n + "_Fill", 0, 0.024, M_FILL), shp(n + "_Flash", 0, 0.036, M_FLASH)
        ap, (h0, h1) = t["appear"], t["hit"]
        if t["kind"] != "anneau" and "move" not in t:
            key(o_fill, "scale", ap, (0.02, 0.02, 1))
            key(o_fill, "scale", h0, (1, 1, 1))
        if "move" in t:
            p0, p1, f0, f1 = t["move"]
            for o in (o_out, o_fill, o_flash):
                key(o, "location", f0, (p0[0], p0[1], 0))
                key(o, "location", f1, (p1[0], p1[1], 0))
        vis(o_out, [(ap, h1 + 5)])
        vis(o_fill, [(ap, h1 + 5)])
        vis(o_flash, [(h0, h1 + 1)])
    for k, e in enumerate(clip["fx"]):
        n = f"Tele_{name}_FX{k + 1}_{e['kind']}"
        if e["kind"] == "wave":
            o = arc_wall(n, 0.86, 1.0, e["a0"], e["a1"], e["h"], M_SAND, tc)
            key(o, "scale", e["f0"], (e["r0"], e["r0"], 1))
            key(o, "scale", e["f1"] - 2, (e["r1"], e["r1"], 0.8))
            key(o, "scale", e["f1"], (e["r1"], e["r1"], 0.05))
            vis(o, [(e["f0"], e["f1"] + 1)])
        elif e["kind"] == "geyser":
            o = spike(n, e["r"], e["h"], M_SAND if k % 2 == 0 else M_SAND_D, tc)
            o.location = (e["center"][0], e["center"][1], 0)
            key(o, "scale", e["f0"], (0.6, 0.6, 0.05))
            key(o, "scale", e["f0"] + 3, (1, 1, 1))
            key(o, "scale", e["f1"], (1.15, 1.15, 0.05))
            vis(o, [(e["f0"], e["f1"] + 1)])
        elif e["kind"] == "mound":
            o = spike(n, e["r"], e["h"], M_SAND_D, tc)
            key(o, "location", e["f0"] + 4, (e["start"][0], e["start"][1], 0))
            key(o, "location", e["f1"], (e["end"][0], e["end"][1], 0))
            vis(o, [(e["f0"], e["off"])])
        elif e["kind"] == "storm":
            for j, (rr, hh, m) in enumerate(((e["r"], e["h"], M_SAND), (e["r"] + 6, e["h"] * 1.3, M_SAND_D), (e["r"] + 12, e["h"] * 1.6, M_SAND))):
                o = arc_wall(f"{n}_{j + 1}", rr, rr + 1.4, 0, 360, hh, m, tc, step=15)
                key(o, "rotation_euler", e["f0"], (0, 0, 0))
                key(o, "rotation_euler", e["f1"], (0, 0, D(540 * (1 if j % 2 == 0 else -1))))
                key(o, "scale", e["f0"], (1, 1, 0.05))
                key(o, "scale", e["f0"] + 5, (1, 1, 1))
                key(o, "scale", e["f1"] - 3, (1, 1, 1))
                key(o, "scale", e["f1"], (1, 1, 0.05))
                vis(o, [(e["f0"], e["f1"] + 1)])


# --------------------------------------------------------------- key the rig
HOOK_REST = {"arm_L": (-22, 0, 8), "elbow_L": (-38, 0, -70)}
ATTACK_CLIPS = {"lame_des_dunes", "sables_mouvants", "plongee", "oeil_du_cyclone"}


def resolve(n, pose, root, attack=False):
    loc, rot = list(NLOC[n]), list(NROT[n])
    if attack and n in HOOK_REST:
        rot = [rot[k] + D(HOOK_REST[n][k]) for k in range(3)]
    if n == "root":
        return list(root[:3]), [0, 0, D(root[6])], list(root[3:6])
    if n == "torso":
        loc[2] += pose.get("bob", 0.0)
    e = pose.get(n)
    if e:
        if e[0] == "d":
            rot = [rot[k] + D(e[1][k]) for k in range(3)]
        elif e[0] == "leg":
            _, th, lift = e
            loc[1] -= HIP_H * math.sin(D(th))
            loc[2] = HIP_H * (1 - math.cos(D(th))) + lift
            rot[0] = -D(th)
    return loc, rot, None


ACTIONS = {}
for name, clip in CLIPS.items():
    ACTIONS[name] = {}
    for n, ob in OBJ.items():
        ad = ob.animation_data_create()
        act = bpy.data.actions.new(f"{name}__{n}")
        ad.action = act
        ACTIONS[name][n] = act
    for fr in sorted(clip["frames"]):
        pose, root = clip["frames"][fr]
        for n, ob in OBJ.items():
            loc, rot, sc = resolve(n, pose, root, name in ATTACK_CLIPS)
            ob.location = loc
            ob.rotation_euler = rot
            ob.keyframe_insert("location", frame=fr)
            ob.keyframe_insert("rotation_euler", frame=fr)
            if sc:
                ob.scale = sc
                ob.keyframe_insert("scale", frame=fr)

# --------------------------------------------------------------------- camera
cd = bpy.data.cameras.new("CAM_Attack")
cd.type = "ORTHO"
cd.clip_end = 500
cam = bpy.data.objects.new("CAM_Attack", cd)
C_PRES.objects.link(cam)
CAM_DIR = Vector((math.sin(D(35)) * math.cos(D(40)), -math.cos(D(35)) * math.cos(D(40)), math.sin(D(40))))
cam.rotation_euler = (-CAM_DIR).to_track_quat("-Z", "Y").to_euler()
scene.camera = cam
ls = bpy.context.view_layer.freestyle_settings.linesets[0]
ls.select_by_collection = True
ls.collection = C_ROOT
scene.render.use_freestyle = True


def walk_lc(lc, fn):
    for ch in lc.children:
        fn(ch)
        walk_lc(ch, fn)


def use_clip(name):
    for n, ob in OBJ.items():
        ob.animation_data.action = ACTIONS[name][n]

    def fn(ch):
        if ch.name.startswith("Tele_"):
            ch.exclude = ch.name != "Tele_" + name
    walk_lc(bpy.context.view_layer.layer_collection, fn)
    tgt, sc = CLIPS[name]["cam"]
    cd.ortho_scale = sc
    cam.location = Vector(tgt) + CAM_DIR * 90
    scene.frame_start, scene.frame_end = 1, CLIPS[name]["end"]


def rend(path, w_, h_):
    scene.render.resolution_x, scene.render.resolution_y = w_, h_
    scene.render.resolution_percentage = 100
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


ONLY = os.environ.get("SOUV_ONLY")
for name, clip in CLIPS.items():
    if ONLY and name not in ONLY.split(","):
        continue
    use_clip(name)
    for fr in clip["keys"]:
        scene.frame_set(fr)
        rend(os.path.join(FRAMES, f"{name}_key_{fr:03d}.png"), 800, 560)
    if os.environ.get("SOUV_NOGIF"):
        continue
    for fr in range(1, clip["end"] + 1, 3):
        scene.frame_set(fr)
        rend(os.path.join(FRAMES, f"{name}_gif_{fr:03d}.png"), 480, 336)

# ------------------------------------------------- NLA clips + glb (character only)
for n, ob in OBJ.items():
    ad = ob.animation_data
    ad.action = None
    for name in CLIPS:
        tr = ad.nla_tracks.new()
        tr.name = name
        st = tr.strips.new(name, 1, ACTIONS[name][n])
        st.name = name
        st.action_frame_end = CLIPS[name]["end"] + (1 if CLIPS[name]["loop"] else 0)
walk_lc(bpy.context.view_layer.layer_collection, lambda ch: setattr(ch, "exclude", False))
scene.frame_set(1)
scene.frame_start, scene.frame_end = 1, 96
for ob in bpy.data.objects:
    ob.select_set(False)
for ob in C_ROOT.all_objects:
    ob.select_set(True)
glb = os.path.join(HERE, "Souverain_des_Dunes_V2_Attacks.glb")
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_yup=True,
                          export_cameras=False, export_lights=False, export_animations=True,
                          export_animation_mode="NLA_TRACKS", export_force_sampling=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "Souverain_des_Dunes_V2_Attacks.blend"))

spec = {"fps": FPS, "units": "studs, the boss at the origin facing -Y (toward the player)",
        "pattern_cycle": ["lame_des_dunes", "sables_mouvants", "plongee", "oeil_du_cyclone"],
        "pattern_notes": "plongee chains straight into oeil_du_cyclone with no walk in between; "
                         "between the other attacks he walks slowly and keeps his distance instead of chasing",
        "clips": {}}
for name, clip in CLIPS.items():
    e = {"frames": [1, clip["end"]], "duration_s": round(clip["end"] / FPS, 2), "loop": clip["loop"], "zones": []}
    for t in clip["teles"]:
        z = {k: v for k, v in t.items() if k not in ("appear", "hit", "move")}
        z.update(appears_frame=t["appear"], hit_frames=list(t["hit"]), warning_s=round((t["hit"][0] - t["appear"]) / FPS, 2))
        if "move" in t:
            z["follows_player_frames"] = [t["move"][2], t["move"][3]]
            z["locked_s_before_hit"] = round((t["hit"][0] - t["move"][3]) / FPS, 2)
        e["zones"].append(z)
    spec["clips"][name] = e
spec["clips"]["lame_des_dunes"]["aim"] = "cone points at the player when the windup starts"
spec["clips"]["sables_mouvants"]["aim"] = "first pit on the player, the next two where he is each time they open"
spec["clips"]["plongee"]["aim"] = "the circle follows the player, then locks; he bursts out at its centre"
spec["clips"]["plongee"]["root_motion"] = {"underground_frames": [15, 62], "demo_exit_xy": [LX, LY]}
spec["clips"]["oeil_du_cyclone"]["aim"] = "centred on the boss; the safe eye is the disc of radius %.1f around him" % EYE
json.dump(spec, open(os.path.join(HERE, "attacks.json"), "w"), indent=1)
print("ATTACKS_DONE", glb)
