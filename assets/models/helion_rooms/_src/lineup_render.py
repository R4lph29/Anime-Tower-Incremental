"""Lineup sheet (Helion rooms; copied from quais_decor/_src/lineup_render.py): every room
prop at true scale, front view (orthographic), on a 1-stud grid (bold line every 5 studs),
with a blocky R15-height marker (5.2 studs) in each row. Loads the EXPORTED .fbx files.

    powershell -File run.ps1 -Script lineup_render.py
Writes renders/_lineup.png.
"""
import bpy, os, sys, math

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import review_lib as R  # noqa: E402

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
R.lights(world="#5E5468", world_k=1.0)

ROWS = [
    (4.9, ["Scaffold_Wood", "MarketStall", "Throne_Sun", "Astrolabe", "Sarcophagus"]),
    (0.0, ["Chest_Sand", "Chest_Tomb", "GoldPile_S", "GoldPile_M", "GoldPile_L", "GoldenDice_CardFan",
           "Torch_Brass"]),
]
GAP = 1.0
FIG_W = 3.2
x_min = x_max = 0.0
for base, names in ROWS:
    obs = [R.load(n) for n in names]
    widths = [(lambda lo, hi: hi.x - lo.x)(*R.bbox(o)) for o in obs]
    total = FIG_W + sum(widths) + GAP * len(obs)
    # the +Y camera sees world +X on its LEFT: lay the row out toward -X so the list reads
    # left to right on the picture
    x = total / 2
    R.figure(x - FIG_W / 2 + 0.2, 0.5, base)
    R.text("R15 ~5.2", (x - FIG_W / 2 + 0.2, 2.6, base - 0.55), 0.3)
    x -= FIG_W + GAP
    for o, n, w in zip(obs, names, widths):
        lo, hi = R.bbox(o)
        cx = x - w / 2
        o.location = (cx - (lo.x + hi.x) / 2, 0.0, base - lo.z)
        d = hi - lo
        R.text("%s\n%.1f x %.1f x %.1f" % (n, d.x, d.z, d.y), (cx, 2.6, base - 0.5), 0.26)
        x -= w + GAP
    x_min, x_max = min(x_min, -total / 2), max(x_max, total / 2)

# grid backdrop: 1-stud lines, every 5 studs bolder (emission: unlit, exact colours)
bpy.ops.mesh.primitive_plane_add(size=1, location=(0, -3.0, 6.0), rotation=(math.radians(90), 0, 0))
g = bpy.context.active_object
g.scale = (x_max - x_min + 4, 20, 1)
m = bpy.data.materials.new("grid")
m.use_nodes = True
nt = m.node_tree
nt.nodes.clear()
out = nt.nodes.new("ShaderNodeOutputMaterial")
em = nt.nodes.new("ShaderNodeEmission")
geo = nt.nodes.new("ShaderNodeNewGeometry")
sep = nt.nodes.new("ShaderNodeSeparateXYZ")
nt.links.new(geo.outputs["Position"], sep.inputs["Vector"])


def line(axis, period, width):
    pp = nt.nodes.new("ShaderNodeMath")
    pp.operation = "PINGPONG"
    nt.links.new(sep.outputs[axis], pp.inputs[0])
    pp.inputs[1].default_value = period / 2
    lt = nt.nodes.new("ShaderNodeMath")
    lt.operation = "LESS_THAN"
    nt.links.new(pp.outputs[0], lt.inputs[0])
    lt.inputs[1].default_value = width
    return lt.outputs[0]


def vmax(a, b):
    mx = nt.nodes.new("ShaderNodeMath")
    mx.operation = "MAXIMUM"
    nt.links.new(a, mx.inputs[0])
    nt.links.new(b, mx.inputs[1])
    return mx.outputs[0]


minor = vmax(line("X", 1.0, 0.018), line("Z", 1.0, 0.018))
major = vmax(line("X", 5.0, 0.04), line("Z", 5.0, 0.04))


def sock(socks, name):
    """ShaderNodeMix carries one socket per data type under the same name: take the colour one."""
    return [x for x in socks if x.name == name and x.type == "RGBA"][0]


def mix(fac, a, b):
    n = nt.nodes.new("ShaderNodeMix")
    n.data_type = "RGBA"
    nt.links.new(fac, n.inputs["Factor"])
    for nm, v in (("A", a), ("B", b)):
        if isinstance(v, str):
            sock(n.inputs, nm).default_value = (*R.Q.lin(v), 1)
        else:
            nt.links.new(v, sock(n.inputs, nm))
    return sock(n.outputs, "Result")


c1 = mix(minor, "#E9E4D8", "#BDB5A3")
c2 = mix(major, c1, "#8C826C")
nt.links.new(c2, em.inputs["Color"])
nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
g.data.materials.append(m)
# row baselines (the floor line each row stands on)
for base, _ in ROWS:
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, -2.9, base - 0.02), rotation=(math.radians(90), 0, 0))
    b = bpy.context.active_object
    b.scale = (x_max - x_min + 4, 0.06, 1)
    b.data.materials.append(R.flat_mat("baseline", "#3C3A48", emit=True))

W = x_max - x_min + 2.0
sc.render.resolution_x, sc.render.resolution_y = 2600, 1300
R.camera((0, 40, 5.7), (0, 0, 5.7), ortho=W)
sc.render.filepath = os.path.join(R.KIT, "renders", "_lineup.png")
bpy.ops.render.render(write_still=True)
print("LINEUP_DONE", sc.render.filepath)
