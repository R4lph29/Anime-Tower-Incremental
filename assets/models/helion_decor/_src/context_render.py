"""Context review for the Helion decor (brief: "a wall bay with pilasters, lanterns on
both sides, a banner, a niche with the cat, a scarab, scatter at the foot, and a
5-stud figure"), built the way decor-direction.md section 4 lays out a room wall, in
the zone 2 materials (docs/design/zone2-helion-sands.md sections 2-3):

  darker sandstone base course 4 studs (two rows of 4 x 2 blocks), a lapis and gold
  band on it, pale sandstone upper wall, a lapis frieze at the top, sandstone pilasters
  16 studs apart, sand pavers on the floor, a plain ceiling at 14.

Bay 1, one story group: the WingedSunDisk over the Banner_SunDisk, a WallLantern_Brass
on each side, the WallNiche with the CatStatue on its floor socket, the ScarabRelief.
Scatter in clumps near the base, the seams and the corners: the three jars at a
pilaster foot, a SandDrift, a SandTrickle from a joint, Cactus_Small by the corner.
A HangingLantern_Brass over the play zone. Bay 2 (to the right on the picture): a door
with a Column_Papyrus each side and the WingedSunDisk over the lintel.

Loads the EXPORTED .fbx files (round trip); warm point lights at each lantern's
LightPoint (build_report), kept low (rule 41).

    powershell -File run.ps1 -Script context_render.py
Writes renders/_context_wall.png, _context_close.png, _context_door.png.
Review pictures, not a level layout: placing the decor is the Studio agent's job.
(Copied from quais_decor/_src/context_render.py, scene rebuilt for zone 2.)
"""
import bpy, os, sys, math, json
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import review_lib as R  # noqa: E402

Q = R.Q
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
R.lights(world="#5A4A4E", world_k=0.9, sun=2.8, fill=0.75)
CEIL = 14.0


def box(name, lo, hi, mat):
    c = [(lo[i] + hi[i]) / 2 for i in range(3)]
    bpy.ops.mesh.primitive_cube_add(size=1, location=c)
    o = bpy.context.active_object
    o.name = name
    o.scale = [hi[i] - lo[i] for i in range(3)]
    o.data.materials.append(mat)
    return o


def brick_mat(name, c1, c2, mortar, w, h, msize, axes="xz"):
    """World-aligned blocks (decor-direction section 1: one pattern, continuous across parts)."""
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


base_m = brick_mat("base_course", "#C08A4E", "#B5814A", "#7E4E26", 4.0, 2.0, 0.05)
upper_m = brick_mat("upper_wall", "#E0B66A", "#D8AC60", "#B07840", 6.0, 3.0, 0.04)
pil_m = brick_mat("pilaster", "#E8C57E", "#E2BD74", "#B98446", 2.0, 2.0, 0.04)
pavers = brick_mat("pavers", "#D8B474", "#CFAA6A", "#A57C48", 4.0, 4.0, 0.05, axes="xy")
lapis = R.flat_mat("lapis", "#1F7A78", 0.6)
gold = R.flat_mat("gold", "#D4A537", 0.45)
ceil_m = R.flat_mat("ceil", "#9A6C3E", 0.9)
dark = R.flat_mat("door_dark", "#2A1A14", 0.95)

# the wall (front +Y). Bay 1: x -8..8 (pilasters at -8 and 8). Bay 2 (the door): x -24..-8.
# The +Y camera sees world +X on its LEFT, so bay 2 shows to the right of bay 1.
DOOR = (-19.0, -13.0, 9.0)                   # opening x0, x1, top


def wall_seg(x0, x1, z0=0.0, z1=CEIL):
    if z0 < 4.0:
        box("base", (x0, -1.0, z0), (x1, 0.0, min(4.0, z1)), base_m)
    if z1 > 4.0:
        box("upper", (x0, -1.0, max(4.0, z0)), (x1, 0.0, z1), upper_m)
    if z0 < 3.84 and z1 > 4.16:
        box("band_gold", (x0, 0.0, 3.84), (x1, 0.1, 4.16), gold)
        box("band_lapis", (x0, 0.0, 3.9), (x1, 0.13, 4.1), lapis)
    if z1 >= CEIL:
        box("frieze_gold", (x0, 0.0, CEIL - 1.0), (x1, 0.16, CEIL - 0.45), gold)
        box("frieze_lapis", (x0, 0.0, CEIL - 0.93), (x1, 0.2, CEIL - 0.52), lapis)


wall_seg(-9.5, 12.5)
wall_seg(-25.5, DOOR[0])
wall_seg(DOOR[1], -9.5)
wall_seg(DOOR[0], DOOR[1], DOOR[2], CEIL)
box("door_dark", (DOOR[0] - 0.5, -4.0, 0.0), (DOOR[1] + 0.5, -1.0, DOOR[2] + 0.5), dark)
for x0, x1 in ((DOOR[0] - 0.45, DOOR[0]), (DOOR[1], DOOR[1] + 0.45)):
    box("jamb", (x0, 0.0, 0.0), (x1, 0.4, DOOR[2]), pil_m)
box("lintel", (DOOR[0] - 0.45, 0.0, DOOR[2]), (DOOR[1] + 0.45, 0.45, DOOR[2] + 0.6), pil_m)
for px in (-24.0, -8.0, 8.0):
    box("pilaster", (px - 0.8, 0.0, 0.0), (px + 0.8, 0.55, CEIL), pil_m)
    box("pil_base", (px - 1.0, 0.0, 0.0), (px + 1.0, 0.75, 0.8), pil_m)
    box("pil_cap", (px - 1.0, 0.0, CEIL - 1.2), (px + 1.0, 0.75, CEIL - 0.3), pil_m)
box("floor", (-27.0, -4.0, -0.4), (13.0, 16.0, 0.0), pavers)
ceil_o = box("ceiling", (-27.0, -4.0, CEIL), (13.0, 16.0, CEIL + 0.4), ceil_m)
ceil_o.visible_shadow = False                # a review stand-in: let the key light reach the wall


def put(name, x, y, z, rz=0.0, scale=1.0):
    o = R.load(name)
    o.location = (x, y, z)
    o.rotation_euler = (0, 0, math.radians(rz))
    o.scale = (scale, scale, scale)
    return o


def wall(name, x, z, roll=0.0, scale=1.0, y=0.0):
    """Wall props: origin at the back centre (x, z centred); roll = rotation in the wall plane."""
    o = R.load(name)
    o.location = (x, y, z)
    o.rotation_euler = (0, math.radians(roll), 0)
    o.scale = (scale, scale, scale)
    return o


def rep(n):
    return json.load(open(os.path.join(R.KIT, n, "build_report.json")))


man = {n: rep(n) for n in ("WallLantern_Brass", "HangingLantern_Brass", "WallNiche", "Banner_SunDisk",
                           "WingedSunDisk", "SandTrickle")}

# ---- bay 1: the story group
ban_h = man["Banner_SunDisk"]["dims_blender_xyz"][2]
wall("Banner_SunDisk", 0.0, 4.3 + ban_h / 2)
wall("WingedSunDisk", 0.0, 11.98)
lanterns = [wall("WallLantern_Brass", sx * 3.0, 8.6) for sx in (-1, 1)]
niche_h = man["WallNiche"]["dims_blender_xyz"][2]
niche_loc = Vector((5.2, 0.0, 4.4 + niche_h / 2))
wall("WallNiche", niche_loc.x, niche_loc.z)
seat = niche_loc + Vector(man["WallNiche"]["niche_floor_blender"])
put("CatStatue", seat.x, seat.y, seat.z)
wall("ScarabRelief", -5.4, 7.0)
hang_at = Vector((-4.5, 6.0, CEIL))
put("HangingLantern_Brass", hang_at.x, hang_at.y, hang_at.z)
# scatter "life": a jar clump at the right pilaster foot, a drift and cacti at the left one,
# a trickle from a base-course joint (nothing crosses the lapis band at z 3.84..4.16)
put("Jar_Clay_A", -6.35, 1.05, 0.0, rz=15)
put("Jar_Clay_B", -5.2, 0.75, 0.0, rz=-30)
put("Jar_Clay_C", -5.75, 1.95, 0.0, rz=40)
put("SandDrift", 5.6, 0.55, 0.0)
put("Cactus_Small", 6.5, 1.25, 0.0, rz=-20)
tr_h = man["SandTrickle"]["dims_blender_xyz"][2]
wall("SandTrickle", 2.1, tr_h / 2)
put("Jar_Clay_C", 3.2, 0.7, 0.0, rz=-10, scale=0.85)
R.figure(-1.0, 4.5)

# ---- bay 2: the door
for cx in (DOOR[0] - 1.9, DOOR[1] + 1.9):
    put("Column_Papyrus", cx, 1.4, 0.0)
wall("WingedSunDisk", (DOOR[0] + DOOR[1]) / 2, DOOR[2] + 0.6 + 1.25, y=0.0)
put("Jar_Clay_B", -11.0, 0.8, 0.0, rz=10)
put("SandDrift", -16.0, 0.55, 0.0)
R.figure(-14.2, 4.0)

# warm lights at the lanterns' LightPoints, kept low so the light stays even (rule 41)
pts = [Vector(o.location) + Vector(man["WallLantern_Brass"]["light_point_blender"]) for o in lanterns]
pts.append(hang_at + Vector(man["HangingLantern_Brass"]["light_point_blender"]))
for p in pts:
    L = bpy.data.lights.new("lamp", "POINT")
    L.energy = 110
    L.color = (1.0, 0.78, 0.5)
    L.shadow_soft_size = 0.4
    lo = bpy.data.objects.new("lamp", L)
    sc.collection.objects.link(lo)
    lo.location = p
    print("LIGHTPOINT", [round(x, 2) for x in p])

sc.render.resolution_x, sc.render.resolution_y = 1600, 1200
R.camera((2.5, 24.0, 6.5), (0.0, 0.0, 7.0), lens=30)
sc.render.filepath = os.path.join(R.KIT, "renders", "_context_wall.png")
bpy.ops.render.render(write_still=True)
sc.render.resolution_x, sc.render.resolution_y = 1600, 1000
R.camera((2.2, 10.5, 5.6), (4.9, 0.0, 4.6), lens=30)
sc.render.filepath = os.path.join(R.KIT, "renders", "_context_close.png")
bpy.ops.render.render(write_still=True)
sc.render.resolution_x, sc.render.resolution_y = 1600, 1200
R.camera((-13.0, 22.0, 5.5), (-16.0, 0.0, 6.6), lens=30)
sc.render.filepath = os.path.join(R.KIT, "renders", "_context_door.png")
bpy.ops.render.render(write_still=True)
print("CONTEXT_DONE")
