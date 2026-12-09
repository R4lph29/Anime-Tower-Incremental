"""Context review (brief: "a wall section 16 studs wide in limestone base + blue upper
wall with a banner, a lantern, a net, barnacle clumps and seaweed, to judge the
density"), built the way decor-direction.md section 4 lays out a room wall:

  limestone block base course 4 studs (two rows of 4 x 2 blocks), turquoise line on
  it, blue cell upper wall, turquoise frieze at the top, limestone pilasters at both
  ends (16 studs apart), planked ceiling with one CeilingBeam meeting the wall on a
  BeamBracket, a HangingLantern over the play zone, sand pavers on the floor.

One story group in the bay (banner, wall lantern, net), the scatter in clumps near
the base course, the seams and the corner (barnacles, seaweed, shells, coral), and a
blocky R15-height figure. Loads the EXPORTED .fbx files; warm point lights at each
lantern's LightPoint (manifest), kept low (rule 41).

    powershell -File run.ps1 -Script context_render.py
Writes renders/_context_wall.png, renders/_context_close.png and renders/_context_ceiling.png
(two CeilingBeams end to end on a BeamBracket, seen from below).
This is a review picture, not a level layout: placing the decor is the Studio agent's job.
"""
import bpy, os, sys, math, json
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import review_lib as R  # noqa: E402

Q = R.Q
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
R.lights(world="#3E4266", world_k=0.9, sun=2.6, fill=0.8)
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


def cell_mat():
    m = bpy.data.materials.new("cells")
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    vo = nt.nodes.new("ShaderNodeTexVoronoi")
    vo.feature = "DISTANCE_TO_EDGE"
    vo.inputs["Scale"].default_value = 0.6
    nt.links.new(geo.outputs["Position"], vo.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.014
    ramp.color_ramp.elements[0].color = (*Q.lin("#18214A"), 1)
    ramp.color_ramp.elements[1].position = 0.03
    ramp.color_ramp.elements[1].color = (*Q.lin("#34488E"), 1)
    nt.links.new(vo.outputs["Distance"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bs.inputs["Base Color"])
    bs.inputs["Roughness"].default_value = 0.92
    return m


lime = brick_mat("limestone", "#D8C9A3", "#CDBC93", "#9C8B68", 4.0, 2.0, 0.05)
planks = brick_mat("planks", "#8A5C36", "#7C5030", "#3A2414", 8.0, 1.0, 0.04, axes="xy")
pavers = brick_mat("pavers", "#C9B48A", "#BEA87C", "#9E8A62", 4.0, 4.0, 0.05, axes="xy")
turq = R.flat_mat("turq", "#2ED6C8", 0.6)
cells = cell_mat()

# the wall (front +Y), 16 studs between pilaster centres, a little more each side
box("base_course", (-9.5, -1.0, 0.0), (9.5, 0.0, 4.0), lime)
box("upper_wall", (-9.5, -1.0, 4.0), (9.5, 0.0, CEIL), cells)
box("trim_base", (-9.5, 0.0, 3.86), (9.5, 0.14, 4.14), turq)
box("frieze", (-9.5, 0.0, CEIL - 0.7), (9.5, 0.2, CEIL - 0.4), turq)
for px in (-8.0, 8.0):
    box("pilaster", (px - 0.8, 0.0, 0.0), (px + 0.8, 0.55, CEIL), lime)
    box("pil_base", (px - 1.0, 0.0, 0.0), (px + 1.0, 0.75, 0.8), lime)
    box("pil_cap", (px - 1.0, 0.0, CEIL - 1.0), (px + 1.0, 0.75, CEIL - 0.25), lime)
box("floor", (-12.0, -1.0, -0.4), (12.0, 16.0, 0.0), pavers)
box("ceiling", (-12.0, -1.0, CEIL), (12.0, 16.0, CEIL + 0.4), planks)


def put(name, x, y, z, rz=0.0, scale=1.0):
    o = R.load(name)
    o.location = (x, y, z)
    o.rotation_euler = (0, 0, math.radians(rz))
    o.scale = (scale, scale, scale)
    return o


def wall(name, x, z, roll=0.0, scale=1.0):
    """Wall props: origin at the back centre; roll = rotation in the wall plane."""
    o = R.load(name)
    o.location = (x, 0.0, z)
    o.rotation_euler = (0, math.radians(roll), 0)
    o.scale = (scale, scale, scale)
    return o


man = {}
for n in ("WallLantern", "HangingLantern", "BeamBracket", "FishingNet_Wall"):
    man[n] = json.load(open(os.path.join(R.KIT, n, "build_report.json")))

# ceiling: one beam from the wall out over the room, on its bracket
beam = put("CeilingBeam", 0.0, 4.0, CEIL, rz=90)
put("CeilingBeam", 0.0, 12.0, CEIL, rz=90)       # a second beam end to end: the joint (rk-recettes step 5)
br_rep = man["BeamBracket"]
seat = Vector(br_rep["beam_seat_blender"])                    # seat top, from the bracket origin
wall("BeamBracket", 0.0, CEIL - 1.2 - seat.z)
put("HangingLantern", 4.5, 6.0, CEIL)
# the bay's story group: net (left on the picture = +X), banner, wall lantern
net_h = man["FishingNet_Wall"]["dims_blender_xyz"][2]
wall("FishingNet_Wall", 4.1, 12.2 - net_h / 2)
wall("Banner_Wall", -2.2, 5.2 + 6.743 / 2)
lan = wall("WallLantern", -5.6, 8.4)
# scatter "life": clumps near the base course, the seams and the corner (decor-direction)
# (nothing crosses the turquoise trim at z 3.86..4.14: clumps sit below or above it)
wall("BarnacleCluster_C", 6.2, 2.9)
wall("BarnacleCluster_A", 5.3, 5.0, roll=25, scale=0.8)
wall("BarnacleCluster_B", -6.4, 1.6, roll=-15)
wall("BarnacleCluster_A", -6.9, 5.3, roll=70, scale=0.7)
wall("BarnacleCluster_B", 1.0, 4.9, roll=8, scale=0.85)
wall("SeaweedTuft", 4.5, 2.7)
wall("SeaweedTuft", 2.2, 2.85, scale=0.85)
wall("SeaweedTuft", -4.6, 2.75, scale=0.9)
put("ShellCluster", -3.6, 0.55, 0.0, rz=20)
put("ShellCluster", 2.9, 0.5, 0.0, rz=-40, scale=0.8)
put("CoralClump", 5.5, 1.5, 0.0, rz=-25)
R.figure(-1.0, 4.0)

# warm lights at the lanterns' LightPoints, kept low so the light stays even (rule 41)
for name, base in (("WallLantern", Vector(lan.location)), ("HangingLantern", Vector((4.5, 6.0, CEIL)))):
    lp = Vector(man[name]["light_point_blender"])
    if name == "HangingLantern":
        p = base + Vector((lp.x, lp.y, lp.z))
    else:
        p = base + lp
    L = bpy.data.lights.new("lamp", "POINT")
    L.energy = 120
    L.color = (1.0, 0.78, 0.5)
    L.shadow_soft_size = 0.4
    lo = bpy.data.objects.new("lamp", L)
    sc.collection.objects.link(lo)
    lo.location = p
    print("LIGHTPOINT", name, [round(x, 2) for x in p])

sc.render.resolution_x, sc.render.resolution_y = 1600, 1200
R.camera((3.0, 24.0, 6.5), (0.0, 0.0, 7.2), lens=30)
sc.render.filepath = os.path.join(R.KIT, "renders", "_context_wall.png")
bpy.ops.render.render(write_still=True)
sc.render.resolution_x, sc.render.resolution_y = 1600, 1000
R.camera((0.5, 7.5, 3.6), (4.2, 0.0, 2.6), lens=30)
sc.render.filepath = os.path.join(R.KIT, "renders", "_context_close.png")
bpy.ops.render.render(write_still=True)
# looking up at the ceiling: the bracket under the beam end, the joint between the two beams
# (a weak bounce from the floor, as the per-prop ceiling renders have: a sun only lights tops)
Lb = bpy.data.lights.new("bounce", "SUN")
Lb.energy = 1.4
Lb.color = (1.0, 0.92, 0.8)
lb = bpy.data.objects.new("bounce", Lb)
sc.collection.objects.link(lb)
lb.rotation_euler = (math.radians(150), 0.0, math.radians(200))
sc.render.resolution_x, sc.render.resolution_y = 1600, 1000
R.camera((5.5, 13.0, 4.0), (0.0, 6.0, 13.2), lens=26)
sc.render.filepath = os.path.join(R.KIT, "renders", "_context_ceiling.png")
bpy.ops.render.render(write_still=True)
print("CONTEXT_DONE")
