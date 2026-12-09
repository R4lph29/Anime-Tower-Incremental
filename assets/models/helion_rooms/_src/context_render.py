"""Context review for the Helion rooms dressing (copied from quais_decor/_src/context_render.py
and rebuilt for zone 2): two sandstone room stand-ins (design doc section 2: sandstone blocks
#E2B86A, lapis-teal frieze, warm light), the props placed as the room concepts group them,
and a blocky R15-height figure (5.2 studs) for scale.

  _context_vault.png   Sand Vault + Sunken Tomb (rooms 99 / 154): the dig scaffold with its
                       basket, the sand chest in the pit, two standing sarcophagi between
                       braziers, the tomb chest, gold piles in the corner
  _context_palace.png  Bazaar / Observatory / smuggler's hall (rooms 132 / 165 / 176): stall,
                       astrolabe, the sun throne on its dais, the dice and card fan, gold piles
  _context_chests.png  close: Chest_Sand next to Chest_Tomb (the rarity read), a figure

Loads the EXPORTED .fbx files; warm point lights at each brazier's FirePoint (manifest).
    powershell -File run.ps1 -Script context_render.py
This is a review picture, not a level layout: placing the props is the Studio agent's job.
"""
import bpy, os, sys, math, json
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import review_lib as R  # noqa: E402

Q = R.Q
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
R.lights(world="#5E5468", world_k=0.9, sun=2.8, fill=0.8)
H = 14.0


def box(name, lo, hi, mat):
    c = [(lo[i] + hi[i]) / 2 for i in range(3)]
    bpy.ops.mesh.primitive_cube_add(size=1, location=c)
    o = bpy.context.active_object
    o.name = name
    o.scale = [hi[i] - lo[i] for i in range(3)]
    o.data.materials.append(mat)
    return o


def brick_mat(name, c1, c2, mortar, w, h, msize, axes="xz"):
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
    br.inputs["Mortar Size"].default_value = msize
    br.inputs["Brick Width"].default_value = w
    br.inputs["Row Height"].default_value = h
    nt.links.new(br.outputs["Color"], bs.inputs["Base Color"])
    bs.inputs["Roughness"].default_value = 0.92
    return m


sand_wall = brick_mat("sandstone", "#E2B86A", "#D6A95C", "#B9783F", 3.0, 1.5, 0.05)
side_wall = brick_mat("sandstone_side", "#D8AC62", "#CC9F56", "#AE7038", 3.0, 1.5, 0.05, axes="yz")
pavers = brick_mat("pavers", "#D2A866", "#C89C5A", "#A27240", 4.0, 4.0, 0.05, axes="xy")
lapis = R.flat_mat("lapis", "#1F7A78", 0.6)
gold = R.flat_mat("gold", "#D4A537", 0.4)
sand = R.flat_mat("sandheap", "#E6C27E", 0.95)


def room(x0, x1):
    box("back", (x0, -1.0, 0.0), (x1, 0.0, H), sand_wall)
    box("frieze", (x0, 0.0, 5.6), (x1, 0.18, 6.2), lapis)
    box("frieze_l", (x0, 0.0, 6.2), (x1, 0.22, 6.35), gold)
    box("side", (x0 - 1.0, -1.0, 0.0), (x0, 20.0, H), side_wall)
    box("floor", (x0 - 1.0, -1.0, -0.4), (x1 + 4.0, 24.0, 0.0), pavers)


def put(name, x, y, z=0.0, rz=0.0, scale=1.0):
    o = R.load(name)
    o.location = (x, y, z)
    o.rotation_euler = (0, 0, math.radians(rz))
    o.scale = (scale, scale, scale)
    return o


def rep(name):
    return json.load(open(os.path.join(R.KIT, name, "build_report.json")))


def fire(name, o):
    p = Vector(rep(name)["points_blender"]["FirePoint"])
    p = Vector(o.location) + p                    # props are placed unrotated (matrix_world is stale here)
    L = bpy.data.lights.new("fire", "POINT")
    L.energy = 90
    L.color = (1.0, 0.72, 0.4)
    L.shadow_soft_size = 0.3
    lo = bpy.data.objects.new("fire", L)
    sc.collection.objects.link(lo)
    lo.location = p + Vector((0, 0, 0.6))
    # a stand-in flame so the brazier reads lit (Roblox Fire effect in game)
    bpy.ops.mesh.primitive_cone_add(radius1=0.42, depth=1.1, location=p + Vector((0, 0, 0.5)))
    fl = bpy.context.active_object
    fl.data.materials.append(R.flat_mat("flame", "#FFB347", emit=True))


def shoot(path, cam, target, lens=30, res=(1600, 1100)):
    sc.render.resolution_x, sc.render.resolution_y = res
    R.camera(cam, target, lens=lens)
    sc.render.filepath = os.path.join(R.KIT, "renders", path)
    bpy.ops.render.render(write_still=True)
    print("CONTEXT", path)


# ---------------------------------------------------------------- vault + tomb (x -16 .. 14)
room(-16.0, 14.0)
# the sand pit of room 99: a low sand heap with the chest half dug out, the scaffold over it
bpy.ops.mesh.primitive_uv_sphere_add(radius=1.0, location=(-8.0, 4.6, -0.55))
heap = bpy.context.active_object
heap.scale = (4.2, 2.6, 0.9)
heap.data.materials.append(sand)
put("Scaffold_Wood", -9.2, 2.6)
put("Chest_Sand", -8.0, 5.4, rz=-12)
put("GoldPile_S", -5.4, 6.4, rz=30)
# the tomb side (room 154): sarcophagi against the wall between braziers, the rare chest
put("Sarcophagus", 2.4, 1.0)
put("Sarcophagus", 6.6, 1.0)
for x in (0.2, 4.5, 8.8):
    t = put("Torch_Brass", x, 1.6)
    fire("Torch_Brass", t)
put("Chest_Tomb", 4.5, 5.6, rz=-8)
put("GoldPile_L", 11.2, 2.4, rz=15)
put("GoldPile_M", 8.6, 5.8, rz=-35)
put("GoldPile_S", 1.4, 6.2, rz=70)
R.figure(-3.0, 8.6)
shoot("_context_vault.png", (-1.0, 26.0, 10.5), (-1.0, 2.0, 2.6), lens=28, res=(1800, 1100))
shoot("_context_chests.png", (-0.2, 13.5, 4.6), (2.0, 5.2, 1.4), lens=35, res=(1600, 1000))

# ---------------------------------------------------------------- palace (moved 60 studs over)
OX = 60.0
room(OX - 16.0, OX + 14.0)
put("MarketStall", OX + 10.0, 2.2)
put("Astrolabe", OX - 11.0, 3.2)
put("Throne_Sun", OX + 0.0, 2.2)
put("GoldenDice_CardFan", OX + 4.6, 2.2, rz=-10)
put("GoldPile_L", OX - 4.8, 2.6, rz=40)
put("GoldPile_M", OX - 3.4, 5.4, rz=0)
put("GoldPile_S", OX + 4.2, 5.8, rz=-20)
put("Chest_Tomb", OX - 6.2, 6.4, rz=20)
for x in (OX - 2.9, OX + 2.9):
    t = put("Torch_Brass", x, 4.9)
    fire("Torch_Brass", t)
R.figure(OX - 7.6, 8.2)
shoot("_context_palace.png", (OX + 0.0, 27.0, 10.5), (OX + 0.0, 2.0, 3.0), lens=28, res=(1800, 1100))
print("CONTEXT_DONE")
