"""Shared helpers for the Helion decor review pictures (copied from quais_decor/_src/review_lib.py) (lineup_render.py, context_render.py).
They load the EXPORTED .fbx files (a round trip, like quais_props/context_render.py),
bake the import transform into the mesh, and bind the RAW atlas: Blender has no
place grade, so the raw atlas is the one that looks right here (the exported files
point at the pre-graded _studio atlas, which is the one for Roblox)."""
import bpy, os, sys, math
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import helion_lib as Q  # noqa: E402

KIT = Q.KIT
ATLAS_RAW = os.path.join(KIT, "atlas", "HelionDecor_atlas.png")
_cache = {}
_mat = {}


def raw_material():
    if "m" not in _mat:
        m = bpy.data.materials.new("M_HelionDecor_raw")
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bs = nt.nodes.new("ShaderNodeBsdfPrincipled")
        tx = nt.nodes.new("ShaderNodeTexImage")
        tx.image = bpy.data.images.load(ATLAS_RAW, check_existing=True)
        tx.image.colorspace_settings.name = "sRGB"
        nt.links.new(tx.outputs["Color"], bs.inputs["Base Color"])
        nt.links.new(bs.outputs["BSDF"], out.inputs["Surface"])
        bs.inputs["Roughness"].default_value = 0.78
        m.use_backface_culling = True
        _mat["m"] = m
    return _mat["m"]


def load(name, sub=None):
    """A linked copy of the exported prop, transforms baked, origin = the exported pivot."""
    if name not in _cache:
        sc = bpy.context.scene
        before = set(bpy.data.objects)
        path = os.path.join(KIT, sub or name, name + ".fbx")
        bpy.ops.import_scene.fbx(filepath=path)
        new = [o for o in bpy.data.objects if o not in before]
        ob = [o for o in new if o.type == "MESH"][0]
        for o in new:
            if o is not ob:
                bpy.data.objects.remove(o)
        ob.data.transform(ob.matrix_world)        # bake the importer's axis/unit transform
        ob.matrix_world.identity()
        ob.data.materials.clear()
        ob.data.materials.append(raw_material())
        ob.hide_render = True
        ob.hide_viewport = True
        _cache[name] = ob
        lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
        hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
        print("LOADED", name, "bbox", [round(x, 3) for x in lo], [round(x, 3) for x in hi])
    src = _cache[name]
    o = src.copy()
    bpy.context.scene.collection.objects.link(o)
    o.hide_render = False
    o.hide_viewport = False
    return o


def bbox(o):
    me = o.data
    lo = Vector([min(v.co[i] for v in me.vertices) for i in range(3)])
    hi = Vector([max(v.co[i] for v in me.vertices) for i in range(3)])
    return lo, hi


def flat_mat(name, hexc, rough=0.9, emit=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    if emit:
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = (*Q.lin(hexc), 1)
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    else:
        b = nt.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*Q.lin(hexc), 1)
        b.inputs["Roughness"].default_value = rough
    return m


def lights(world="#4A4F78", world_k=1.0, sun=3.2, fill=0.9):
    """Same stage as the per-prop renders: warm key from the upper left front, cool
    fill from the front right (Blender +Y is the props' front)."""
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 48
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (*Q.lin(world), 1)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = world_k
    for nm, en, rot, col in (("sun", sun, (42, 0, 215), (1.0, 0.94, 0.84)),
                             ("fill", fill, (60, 0, 150), (0.72, 0.8, 1.0))):
        L = bpy.data.lights.new(nm, "SUN")
        L.energy = en
        L.color = col
        L.angle = math.radians(8)
        lo = bpy.data.objects.new(nm, L)
        sc.collection.objects.link(lo)
        lo.rotation_euler = tuple(math.radians(a) for a in rot)


def text(body, loc, size=0.3, hexc="#262838", align="CENTER"):
    """A label facing the +Y camera, reading left to right from it."""
    cu = bpy.data.curves.new("txt", "FONT")
    cu.body = body
    cu.size = size
    cu.align_x = align
    o = bpy.data.objects.new("txt", cu)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (math.radians(90), 0, math.radians(180))
    o.data.materials.append(flat_mat("txt_" + hexc, hexc, emit=True))
    return o


def figure(x, y, z=0.0):
    """Blocky stand-in, 5 studs to the head top (legs 2, torso 1.9, head 1.1): the brief's
    5-stud figure, a scale marker, not a rig."""
    skin = flat_mat("fig_skin", "#E8C9A4", 0.8)
    shirt = flat_mat("fig_shirt", "#3C6FD0", 0.8)
    pants = flat_mat("fig_pants", "#2A2F4A", 0.8)
    for (sx, sy, sz, cx, cz, mat) in ((0.9, 0.9, 2, -0.5, 1, pants), (0.9, 0.9, 2, 0.5, 1, pants),
                                      (2, 1, 1.9, 0, 2.95, shirt), (0.9, 0.9, 1.9, -1.5, 2.95, skin),
                                      (0.9, 0.9, 1.9, 1.5, 2.95, skin), (1.1, 1.1, 1.1, 0, 4.45, skin)):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x + cx, y, z + cz))
        b = bpy.context.active_object
        b.scale = (sx, sy, sz)
        b.data.materials.append(mat)


def camera(loc, target, lens=35.0, ortho=None):
    sc = bpy.context.scene
    cd = bpy.data.cameras.new("cam")
    if ortho:
        cd.type = "ORTHO"
        cd.ortho_scale = ortho
    else:
        cd.lens = lens
    cam = bpy.data.objects.new("cam", cd)
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return cam
