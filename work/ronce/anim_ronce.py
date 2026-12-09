"""Ronce: 3 attack patterns + idle + walk, with red ground telegraphs.

blender --background --python anim_ronce.py
Reads Ronce_Zone01.blend, writes Ronce_Zone01_Attacks.blend / .glb, attacks.json, attack_frames/.
"""
import bpy, math, os, json
from mathutils import Vector

D = math.radians
HERE = os.path.dirname(os.path.abspath(__file__))
FRAMES = os.path.join(HERE, "attack_frames")
os.makedirs(FRAMES, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, "Ronce_Zone01.blend"))
scene = bpy.context.scene
C_ROOT = bpy.data.collections["Ronce_Zone01"]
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
    if not m.node_tree:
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
    if not m.node_tree:
        m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = hex_lin(col) + [1]
    b.inputs["Roughness"].default_value = rough
    return m


M_OUT = mat_emit("Tele_Outline", "#7A0F12", 1.0, 0.9)
M_FILL = mat_emit("Tele_Fill", "#E3262B", 1.5, 0.62)
M_FLASH = mat_emit("Tele_Flash", "#FF2A1E", 2.1, 0.92)
M_FLOOR = mat_flat("Arena_Floor", "#5A4A66")
M_RING = mat_flat("Arena_Ring", "#3F3249")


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


def lane(name, half_w, length, z, mat, near_y, grow=0.0, coll=None):
    """Rectangle running from near_y toward -Y; origin on the near edge."""
    v = [(-half_w - grow, grow, z), (half_w + grow, grow, z), (half_w + grow, -length - grow, z), (-half_w - grow, -length - grow, z)]
    return poly_obj(name, v, [(0, 1, 2, 3)], mat, (0, near_y, 0), coll)


def octagon(r):
    return [(r * math.cos(D(22.5 + 45 * i)), r * math.sin(D(22.5 + 45 * i))) for i in range(8)]


oc = octagon(26)
v = [(x, y, 0.0) for x, y in oc] + [(x, y, -0.6) for x, y in oc]
f = [tuple(range(8)), tuple(range(8, 16))[::-1]] + [(i, (i + 1) % 8, 8 + (i + 1) % 8, 8 + i) for i in range(8)]
poly_obj("Arena_Floor", v, f, M_FLOOR)
for r in (5, 10, 15, 20):
    sector(f"Arena_Ring_{r}", r - 0.06, r + 0.06, 0, 360, 0.004, M_RING)

# --------------------------------------------------------------- character rig
NAMES = {
    "root": "Ronce_Zone01_Root", "torso": "Ronce_Torso_PIV", "head": "Ronce_Head_PIV",
    "arm_R": "Ronce_Arm_R_PIV", "elbow_R": "Ronce_Elbow_R_PIV",
    "arm_L": "Ronce_Arm_L_PIV", "elbow_L": "Ronce_Elbow_L_PIV",
    "leg_L": "Ronce_Leg_L_PIV", "leg_R": "Ronce_Leg_R_PIV",
}
OBJ = {k: bpy.data.objects[v] for k, v in NAMES.items()}
NROT = {k: tuple(o.rotation_euler) for k, o in OBJ.items()}
NLOC = {k: tuple(o.location) for k, o in OBJ.items()}
HIP_H = 4.2


def A(x, y=0.0, z=0.0):
    return ("a", (x, y, z))


def Dl(x, y=0.0, z=0.0):
    return ("d", (x, y, z))


def Leg(theta, lift=0.0, ybase=None):
    """Swing about the hip: theta > 0 puts the foot forward."""
    return ("leg", theta, lift, ybase)


def arms(x, spread=8, el=-14):
    return {"arm_R": A(x, spread, 0), "arm_L": A(x, -spread, 0), "elbow_R": A(el), "elbow_L": A(el)}


def P(**kw):
    return kw


def R(z=0.0, s=(1, 1, 1), x=0.0, y=0.0):
    return (x, y, z) + tuple(s)


CLIPS = {}

# 1. POINGS - Marteau d'abordage: double smash, circle just in front
a = {}
a[1] = ({}, R())
a[10] = (P(torso=Dl(-6), **arms(-20, 8, -35)), R(s=(1.03, 1.03, 0.94)))
a[26] = (P(torso=Dl(-16), head=Dl(-10), **arms(-168)), R(s=(0.98, 0.98, 1.04)))
a[32] = (P(torso=Dl(-20), head=Dl(-12), **arms(-176)), R(s=(0.98, 0.98, 1.05)))
a[37] = (P(torso=Dl(20), head=Dl(0), **arms(-110, 8, -10)), R())
a[40] = (P(torso=Dl(62), head=Dl(14), **arms(-72, 8, -6)), R(s=(1.02, 1.02, 0.97)))
a[44] = (P(torso=Dl(58), head=Dl(12), **arms(-66, 8, -6)), R(s=(1, 1, 0.98)))
a[58] = (P(torso=Dl(28), head=Dl(6), **arms(-30, 8, -24)), R())
a[72] = ({}, R())
CLIPS["marteau_abordage"] = dict(frames=a, end=72, loop=False, cam=((0, -2.5, 5.6), 31),
                                 tele=dict(kind="cercle", center=(0, -4.6), r=4.8, appear=1, hit=(40, 44)),
                                 keys=[1, 10, 26, 37, 40, 44, 58, 72])

# 2. SCIE - Charge de la scie: crouch, then dash nose-first along a lane toward the player
DASH = 15.0
b = {}
b[1] = ({}, R())
b[12] = (P(torso=Dl(20), head=Dl(-14), **arms(35, 16, -40)), R(y=1.0, s=(1.04, 1.04, 0.93)))
b[30] = (P(torso=Dl(27), head=Dl(-21), **arms(48, 18, -45)), R(y=1.5, s=(1.05, 1.05, 0.9)))
b[33] = (P(torso=Dl(27), head=Dl(-21), **arms(48, 18, -45)), R(y=1.4, s=(1.05, 1.05, 0.9)))
b[42] = (P(torso=Dl(34), head=Dl(-30), leg_L=Leg(24, 0, -0.4), leg_R=Leg(-24, 0, -0.4), **arms(62, 20, -20)),
         R(y=-DASH + 1.0, s=(0.97, 0.97, 1.03)))
b[46] = (P(torso=Dl(-8), head=Dl(6), leg_L=Leg(12, 0, -0.4), leg_R=Leg(-8, 0, -0.4), **arms(-30, 14, -30)),
         R(y=-DASH, s=(1.03, 1.03, 0.96)))
b[60] = (P(torso=Dl(2), **arms(-10, 12, -24)), R(y=-DASH))
b[76] = ({}, R(y=-DASH))
CLIPS["charge_scie"] = dict(frames=b, end=76, loop=False, cam=((0, -7.5, 5.6), 42),
                            tele=dict(kind="couloir", near_y=-1.0, length=DASH + 2.0, half_w=3.2, appear=1, hit=(33, 44)),
                            keys=[1, 12, 30, 36, 39, 42, 46, 76])

# 3. SAUT - Saut abyssal: leaps out of sight, red circle marks the landing, then he drops on it
LX, LY, SKY = 3.0, -9.0, 46.0
c = {}
c[1] = ({}, R())
c[10] = (P(torso=Dl(14), head=Dl(6), **arms(35, 14, -10)), R(s=(1.06, 1.06, 0.88)))
c[14] = (P(**arms(-60, 14, -20)), R(z=0.3, s=(0.96, 0.96, 1.08)))
c[22] = (P(torso=Dl(-8), head=Dl(-6), **arms(-160, 22, -12)), R(z=SKY, s=(0.97, 0.97, 1.06)))
c[24] = (P(torso=Dl(-8), head=Dl(-6), **arms(-160, 22, -12)), R(x=LX, y=LY, z=SKY, s=(0.97, 0.97, 1.06)))
c[52] = (P(torso=Dl(-12), head=Dl(-8), **arms(-168, 22, -12)), R(x=LX, y=LY, z=SKY, s=(0.97, 0.97, 1.06)))
c[58] = (P(torso=Dl(22), head=Dl(10), **arms(10, 24, -8)), R(x=LX, y=LY, s=(1.1, 1.1, 0.84)))
c[62] = (P(torso=Dl(10), head=Dl(4), **arms(0, 20, -12)), R(x=LX, y=LY, s=(0.99, 0.99, 1.03)))
c[70] = (P(torso=Dl(4), head=Dl(2), **arms(-10, 14, -20)), R(x=LX, y=LY))
c[90] = ({}, R(x=LX, y=LY))
CLIPS["saut_abyssal"] = dict(frames=c, end=90, loop=False, cam=((1.5, -5.0, 5.6), 36),
                             tele=dict(kind="cercle", center=(LX, LY), r=6.0, appear=22, hit=(58, 63)),
                             keys=[1, 10, 16, 30, 50, 58, 62, 90])

# 4. ARRET - idle loop: slow breathing, fists hang heavy
i = {}
rest = dict(arm_R=Dl(0), arm_L=Dl(0))
i[1] = ({}, R())
i[13] = (P(torso=Dl(-1.5), head=Dl(1.5), arm_R=Dl(0, 2.5, 0), arm_L=Dl(-2, -2, 0), elbow_L=Dl(-3)), R(s=(1.008, 1.012, 1.012)))
i[25] = (P(torso=Dl(-2.5, 0, 1.5), head=Dl(2.5, 0, -2), arm_R=Dl(1, 4, 0), arm_L=Dl(-3, -3, 0), elbow_L=Dl(-5)), R(s=(1.012, 1.018, 1.018)))
i[37] = (P(torso=Dl(-1, 0, 1), head=Dl(1, 0, -1), arm_R=Dl(0, 2, 0), arm_L=Dl(-1, -1, 0), elbow_L=Dl(-2)), R(s=(1.004, 1.006, 1.006)))
i[49] = ({}, R())
CLIPS["arret"] = dict(frames=i, end=48, loop=True, cam=((0, -1.5, 5.6), 22), tele=None, keys=[1, 7, 13, 19, 25, 31, 37, 43])

# 5. MARCHE - heavy in-place walk loop
w = {}
YB = -0.2


def step(lt, ll, rt, rl, tw, bob, ar, al):
    return P(leg_L=Leg(lt, ll, YB), leg_R=Leg(rt, rl, YB), torso=Dl(5, 0, tw), head=Dl(-3, 0, -tw * 0.7), bob=bob,
             arm_R=A(ar, 10, 0), arm_L=A(al, -10, 0), elbow_R=A(-26), elbow_L=A(-26))


w[1] = (step(16, 0, -16, 0, -6, -0.1, -22, 18), R())
w[9] = (step(0, 0, 0, 0.75, 0, 0.12, -2, -2), R())
w[17] = (step(-16, 0, 16, 0, 6, -0.1, 18, -22), R())
w[25] = (step(0, 0.75, 0, 0, 0, 0.12, -2, -2), R())
w[33] = (step(16, 0, -16, 0, -6, -0.1, -22, 18), R())
CLIPS["marche"] = dict(frames=w, end=32, loop=True, cam=((0, -1.5, 5.6), 22), tele=None, keys=[1, 5, 9, 13, 17, 21, 25, 29])

# ------------------------------------------------------------------ telegraphs
TELE_COLL = {}
for key, clip in CLIPS.items():
    t = clip["tele"]
    if not t:
        continue
    tc = bpy.data.collections.new("Tele_" + key)
    C_PRES.children.link(tc)
    TELE_COLL[key] = tc
    if t["kind"] == "cercle":
        ob_out = sector(f"Tele_{key}_Outline", 0, t["r"] + 0.3, 0, 360, 0.012, M_OUT, t["center"], tc)
        ob_fill = sector(f"Tele_{key}_Fill", 0, t["r"], 0, 360, 0.024, M_FILL, t["center"], tc)
        ob_flash = sector(f"Tele_{key}_Flash", 0, t["r"], 0, 360, 0.036, M_FLASH, t["center"], tc)
        s0 = (0.02, 0.02, 1)
    else:
        ob_out = lane(f"Tele_{key}_Outline", t["half_w"], t["length"], 0.012, M_OUT, t["near_y"], 0.3, tc)
        ob_fill = lane(f"Tele_{key}_Fill", t["half_w"], t["length"], 0.024, M_FILL, t["near_y"], 0, tc)
        ob_flash = lane(f"Tele_{key}_Flash", t["half_w"], t["length"], 0.036, M_FLASH, t["near_y"], 0, tc)
        s0 = (1, 0.02, 1)
    ap, (h0, h1) = t["appear"], t["hit"]
    ob_fill.scale = s0
    ob_fill.keyframe_insert("scale", frame=ap)
    ob_fill.scale = (1, 1, 1)
    ob_fill.keyframe_insert("scale", frame=h0)

    def vis(ob, spans):
        fr = 1
        ob.hide_render = True
        ob.keyframe_insert("hide_render", frame=0)
        for on, off in spans:
            ob.hide_render = False
            ob.keyframe_insert("hide_render", frame=on)
            ob.hide_render = True
            ob.keyframe_insert("hide_render", frame=off)

    vis(ob_out, [(ap, h1 + 6)])
    vis(ob_fill, [(ap, h1 + 6)])
    vis(ob_flash, [(h0, h1 + 1)])

# --------------------------------------------------------------- key the rig
def resolve(n, pose, root):
    loc, rot = list(NLOC[n]), list(NROT[n])
    if n == "root":
        return list(root[:3]), rot, list(root[3:])
    if n == "torso":
        loc[2] += pose.get("bob", 0.0)
    e = pose.get(n)
    if e:
        if e[0] == "a":
            rot = [D(x) for x in e[1]]
        elif e[0] == "d":
            rot = [rot[i] + D(e[1][i]) for i in range(3)]
        elif e[0] == "leg":
            _, th, lift, yb = e
            if yb is not None:
                loc[1] = yb
            loc[1] -= HIP_H * math.sin(D(th))
            loc[2] = HIP_H * (1 - math.cos(D(th))) + lift
            rot[0] = -D(th)
    return loc, rot, None


ACTIONS = {}
for key, clip in CLIPS.items():
    ACTIONS[key] = {}
    for n, ob in OBJ.items():
        ad = ob.animation_data_create()
        act = bpy.data.actions.new(f"{key}__{n}")
        ad.action = act
        ACTIONS[key][n] = act
    for fr in sorted(clip["frames"]):
        pose, root = clip["frames"][fr]
        for n, ob in OBJ.items():
            loc, rot, sc = resolve(n, pose, root)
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
CAM_DIR = Vector((-math.sin(D(35)) * math.cos(D(40)), -math.cos(D(35)) * math.cos(D(40)), math.sin(D(40))))
cam.rotation_euler = (-CAM_DIR).to_track_quat("-Z", "Y").to_euler()
scene.camera = cam

fs = bpy.context.view_layer.freestyle_settings
ls = fs.linesets[0]
ls.select_by_collection = True
ls.collection = C_ROOT


def walk_lc(lc, fn):
    for ch in lc.children:
        fn(ch)
        walk_lc(ch, fn)


def use_clip(key):
    for n, ob in OBJ.items():
        ob.animation_data.action = ACTIONS[key][n]

    def fn(ch):
        if ch.name.startswith("Tele_"):
            ch.exclude = ch.name != "Tele_" + key
    walk_lc(bpy.context.view_layer.layer_collection, fn)
    tgt, sc = CLIPS[key]["cam"]
    cd.ortho_scale = sc
    cam.location = Vector(tgt) + CAM_DIR * 80
    scene.frame_start, scene.frame_end = 1, CLIPS[key]["end"]


def rend(path, w_, h_):
    scene.render.resolution_x, scene.render.resolution_y = w_, h_
    scene.render.resolution_percentage = 100
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


for key, clip in CLIPS.items():
    use_clip(key)
    for fr in clip["keys"]:
        scene.frame_set(fr)
        rend(os.path.join(FRAMES, f"{key}_key_{fr:03d}.png"), 800, 560)
    for fr in range(1, clip["end"] + 1, 2):
        scene.frame_set(fr)
        rend(os.path.join(FRAMES, f"{key}_gif_{fr:03d}.png"), 520, 364)

# ------------------------------------------------- NLA clips + glb (character only)
for n, ob in OBJ.items():
    ad = ob.animation_data
    ad.action = None
    for key in CLIPS:
        tr = ad.nla_tracks.new()
        tr.name = key
        st = tr.strips.new(key, 1, ACTIONS[key][n])
        st.name = key
        st.action_frame_end = CLIPS[key]["end"] + (1 if CLIPS[key]["loop"] else 0)
walk_lc(bpy.context.view_layer.layer_collection, lambda ch: setattr(ch, "exclude", False))
scene.frame_set(1)
scene.frame_start, scene.frame_end = 1, 90
for ob in bpy.data.objects:
    ob.select_set(False)
for ob in C_ROOT.all_objects:
    ob.select_set(True)
glb = os.path.join(HERE, "Ronce_Zone01_Attacks.glb")
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_yup=True,
                          export_cameras=False, export_lights=False, export_animations=True,
                          export_animation_mode="NLA_TRACKS", export_force_sampling=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "Ronce_Zone01_Attacks.blend"))

spec = {"fps": FPS, "units": "studs, Ronce at origin facing -Y (toward the player)",
        "pattern_cycle": ["marteau_abordage", "charge_scie", "saut_abyssal"],
        "between_attacks": "marche toward the player, arret when in range or recovering", "clips": {}}
for key, clip in CLIPS.items():
    e = {"frames": [1, clip["end"]], "duration_s": round(clip["end"] / FPS, 2), "loop": clip["loop"]}
    t = clip["tele"]
    if t:
        e["zone"] = {k: v for k, v in t.items() if k not in ("appear", "hit")}
        e["zone_appears_frame"] = t["appear"]
        e["hit_frames"] = list(t["hit"])
        e["warning_s"] = round((t["hit"][0] - t["appear"]) / FPS, 2)
    if key == "charge_scie":
        e["root_motion"] = {"dash_studs": DASH, "dash_frames": [33, 46]}
        e["aim"] = "lane points at the player's position when the windup starts"
    if key == "saut_abyssal":
        e["root_motion"] = {"gone_frames": [22, 52], "demo_landing_xy": [LX, LY]}
        e["aim"] = "circle centred on the player's position when Ronce leaves the screen"
    spec["clips"][key] = e
json.dump(spec, open(os.path.join(HERE, "attacks.json"), "w"), indent=1)
print("ATTACKS_DONE", glb)
