"""Context review (game-asset-modeling stage 7 + environment-artist): the kit
placed WITH INTENT the way the Crate Pier would use it (rules 35 and 37):
a roped pick-up zone with an entrance gap, crates inside it, the stack, barrel,
bollard and rope coil at the pier edge, lamps on both sides, and a 5-stud
blocky figure for scale. Loads the EXPORTED .fbx files (round-trip check).

    blender -b --factory-startup -P context_render.py
Writes renders/_context_gameplay.png and renders/_context_close.png.
This is a review picture, not a level layout: the room's real placement is the
controller's job.
"""
import bpy, os, sys, math
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import quais_lib as Q  # noqa: E402

KIT = Q.KIT
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
cache = {}


def load(name):
    if name not in cache:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=os.path.join(KIT, name, name + ".fbx"))
        ob = [o for o in bpy.data.objects if o not in before and o.type == "MESH"][0]
        ob.location = (0, 0, 0)
        ob.rotation_euler = (0, 0, 0)
        cache[name] = ob
        ob.hide_render = True
    src = cache[name]
    o = src.copy()
    sc.collection.objects.link(o)
    o.hide_render = False
    return o


def place(name, x, y, rz=0.0, z=0.0):
    o = load(name)
    o.location = (x, y, z)
    o.rotation_euler = (0, 0, math.radians(rz))
    return o


# deck: warm planks running along X
bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
deck = bpy.context.active_object
deck.scale = (70, 48, 1)
m = bpy.data.materials.new("deck")
m.use_nodes = True
nt = m.node_tree
bs = nt.nodes["Principled BSDF"]
br = nt.nodes.new("ShaderNodeTexBrick")
br.inputs["Color1"].default_value = (*Q.lin("#9A6A40"), 1)
br.inputs["Color2"].default_value = (*Q.lin("#8A5C36"), 1)
br.inputs["Mortar"].default_value = (*Q.lin("#4A2E18"), 1)
br.inputs["Scale"].default_value = 1.0
br.inputs["Mortar Size"].default_value = 0.02
br.inputs["Brick Width"].default_value = 6.0
br.inputs["Row Height"].default_value = 1.2
tc = nt.nodes.new("ShaderNodeTexCoord")
nt.links.new(tc.outputs["Object"], br.inputs["Vector"])
mp = nt.nodes.new("ShaderNodeMapping")
mp.inputs["Scale"].default_value = (70, 48, 1)
nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
nt.links.new(mp.outputs["Vector"], br.inputs["Vector"])
nt.links.new(br.outputs["Color"], bs.inputs["Base Color"])
bs.inputs["Roughness"].default_value = 0.9
deck.data.materials.append(m)
# the zone floor: a slightly lighter inset so the zone reads (as the room does)
bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0.06))
zf = bpy.context.active_object
zf.scale = (24, 16, 1)
zm = bpy.data.materials.new("zone")
zm.use_nodes = True
zm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*Q.lin("#B98A5A"), 1)
zf.data.materials.append(zm)

# the roped zone: 24 x 16, posts every 8 studs, entrance gap on the front (+Y) side
X0, X1, Y0, Y1 = -12, 12, -8, 8
for x in (-12, -4, 4):
    place("PierBorderPost", x, Y0, 0)              # back row, ropes along +X
for y in (-8, 0):
    place("PierBorderPost", X1, y, 90)             # right side, ropes along +Y
place("PierBorderPost", X1, Y1, 180)               # front right corner, rope toward -X
place("PierBorderPost_End", 4, Y1, 0)              # entrance: gap between x = -4 and x = 4
place("PierBorderPost", -4, Y1, 180)               # front left run toward -X
place("PierBorderPost", X0, Y1, 270)               # left side, ropes along -Y
place("PierBorderPost", X0, 0, 270)

# pickups inside the zone
for (x, y, r) in ((-7, -3, 8), (-1, -4.5, -12), (6, -2.5, 20), (-5, 3, -5), (3, 3.5, 35)):
    place("Crate_Wood", x, y, r)
place("Crate_Gold", 8.5, 3.0, 12)

# the pier edge behind the zone: stack + barrel, bollard with its rope coil, lamps both sides
place("CrateStack", -17.5, -14, 0)
place("Barrel", -12.5, -15.2, 0)
place("Barrel", -21.5, -10.5, 30)
place("Bollard", 9, -14.5, 180)
place("RopeCoil", 13.5, -14.8, 0)
place("LampPost", -17, 10, 0)
place("LampPost", 17, 10, 0)
place("LampPost", -17, -6, 0)
place("LampPost", 17, -6, 0)

# 5-stud blocky figure at the entrance for scale
fig = bpy.data.materials.new("fig")
fig.use_nodes = True
fig.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*Q.lin("#E8C9A4"), 1)
shirt = bpy.data.materials.new("shirt")
shirt.use_nodes = True
shirt.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*Q.lin("#3C6FD0"), 1)
for (sx, sy, sz, cx, cz, mat) in ((0.9, 0.9, 2, -0.5, 1, shirt), (0.9, 0.9, 2, 0.5, 1, shirt),
                                  (2, 1, 2, 0, 3, shirt), (0.9, 0.9, 2, -1.5, 3, fig), (0.9, 0.9, 2, 1.5, 3, fig),
                                  (1.2, 1.2, 1.2, 0, 4.6, fig)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, 11, cz))
    b = bpy.context.active_object
    b.scale = (sx, sy, sz)
    b.data.materials.append(mat)

# lighting: warm sun + cool sky, Roblox-ish
sc.render.engine = "BLENDER_EEVEE"
sc.eevee.taa_render_samples = 48
sc.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w")
sc.world = w
w.use_nodes = True
w.node_tree.nodes["Background"].inputs["Color"].default_value = (*Q.lin("#55597A"), 1)
w.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
for nm, en, rot, col in (("sun", 3.0, (42, 0, 35), (1, 0.95, 0.86)), ("fill", 0.8, (60, 0, -150), (0.75, 0.82, 1))):
    L = bpy.data.lights.new(nm, "SUN")
    L.energy = en
    L.color = col
    L.angle = math.radians(8)
    lo = bpy.data.objects.new(nm, L)
    sc.collection.objects.link(lo)
    lo.rotation_euler = tuple(math.radians(a) for a in rot)
# the lamps' light spots (light_spot_blender in the manifest)
for (x, y) in ((-17, 10), (17, 10), (-17, -6), (17, -6)):
    L = bpy.data.lights.new("lamp", "POINT")
    L.energy = 600
    L.color = (1.0, 0.72, 0.38)
    L.shadow_soft_size = 0.4
    lo = bpy.data.objects.new("lamp", L)
    sc.collection.objects.link(lo)
    lo.location = (x, y, 8.53)

cam_d = bpy.data.cameras.new("cam")
cam = bpy.data.objects.new("cam", cam_d)
sc.collection.objects.link(cam)
sc.camera = cam
sc.render.resolution_x, sc.render.resolution_y = 1600, 900


def shot(path, loc, target, lens):
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam_d.lens = lens
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


shot(os.path.join(KIT, "renders", "_context_gameplay.png"), (0, 40, 38), (0, -2, 0), 30)
shot(os.path.join(KIT, "renders", "_context_close.png"), (14, 16, 11), (-2, -4, 1.5), 32)
print("CONTEXT_DONE")
