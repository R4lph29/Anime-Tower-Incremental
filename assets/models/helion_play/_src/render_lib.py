"""render_lib.py -- review pictures for the Helion gameplay kit (EEVEE).

Adapted from assets/models/quais_decor/_src/review_lib.py and decor_props.render_prop
(copied, not imported). Two uses:
  * render_group(): the per-prop sheet, called by helion_props.py on the built meshes;
  * load_group(): the EXPORTED .fbx of a group, re-imported (a round trip), each mesh kept
    by name, bound to the RAW atlas, for lineup_render.py and context_render.py.

Blender has no place grade, so the RAW atlas is the one that looks right here (the
exported files point at the pre-graded _studio atlas, the one for Roblox). The glass is
shown with a see-through review material (Studio sets its Transparency), and "lit" meshes
(glyphs, rays) can be shown with a gold emission (the game switches them to Neon).
"""
import bpy, os, sys, math
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import helion_lib as Q  # noqa: E402

KIT = Q.KIT
ATLAS_RAW = os.path.join(KIT, "atlas", "HelionPlay_atlas.png")
LIT_GOLD = "#FFD45A"

# ----------------------------------------------------------------- materials


def _nodes(idb):
    """Blender 5 deprecates use_nodes (always on); older builds still need it."""
    try:
        idb.use_nodes = True
    except Exception:
        pass
    return idb.node_tree


def flat_mat(name, hexc, rough=0.9, emit=False, strength=1.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    nt = _nodes(m)
    if emit:
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = (*Q.lin(hexc), 1)
        em.inputs["Strength"].default_value = strength
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    else:
        b = nt.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*Q.lin(hexc), 1)
        b.inputs["Roughness"].default_value = rough
    return m


def raw_material():
    m = bpy.data.materials.get("M_HelionPlay_raw")
    if m:
        return m
    m = bpy.data.materials.new("M_HelionPlay_raw")
    nt = _nodes(m)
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
    return m


def glass_material(alpha=0.32):
    """Stand-in for Studio's Transparency on Incubator_Glass: the painted texture, see-through."""
    m = bpy.data.materials.get("M_review_glass")
    if m:
        return m
    m = bpy.data.materials.new("M_review_glass")
    nt = _nodes(m)
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bs = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(ATLAS_RAW, check_existing=True)
    nt.links.new(tx.outputs["Color"], bs.inputs["Base Color"])
    nt.links.new(bs.outputs["BSDF"], out.inputs["Surface"])
    bs.inputs["Roughness"].default_value = 0.15
    bs.inputs["Alpha"].default_value = alpha
    try:
        m.surface_render_method = "BLENDED"
    except Exception:
        pass
    m.use_backface_culling = True
    return m


def lit_material():
    """Stand-in for the game's lit state (Material Neon, Color #FFD45A)."""
    m = bpy.data.materials.get("M_review_lit")
    if m:
        return m
    m = bpy.data.materials.new("M_review_lit")
    nt = _nodes(m)
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*Q.lin(LIT_GOLD), 1)
    em.inputs["Strength"].default_value = 2.2
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return m


def brick_mat(name, c1, c2, mortar, w, h, msize, axes="xz", scale=1.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    nt = _nodes(m)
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
    br.inputs["Scale"].default_value = scale
    br.inputs["Mortar Size"].default_value = msize
    br.inputs["Brick Width"].default_value = w
    br.inputs["Row Height"].default_value = h
    nt.links.new(br.outputs["Color"], bs.inputs["Base Color"])
    bs.inputs["Roughness"].default_value = 0.92
    return m


def sandstone_wall():
    return brick_mat("_sand_wall", "#E0B46C", "#D6A962", "#A9773F", 4.0, 2.0, 0.04)


def pavers():
    return brick_mat("_pavers", "#D9B06C", "#CFA463", "#A8783F", 4.0, 4.0, 0.035, axes="xy")

# ----------------------------------------------------------------- stage


def lights(world="#7A6650", world_k=1.0, sun=3.0, fill=0.8):
    """Warm key from the upper LEFT FRONT (the side the painter's folds assume), cool fill
    from the front right. Blender +Y is the props' front, so both shine toward -Y."""
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    try:
        sc.eevee.taa_render_samples = 48
    except Exception:
        pass
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    w = sc.world or bpy.data.worlds.new("w")
    sc.world = w
    nt = _nodes(w)
    bg = nt.nodes.get("Background")
    bg.inputs["Color"].default_value = (*Q.lin(world), 1)
    bg.inputs["Strength"].default_value = world_k
    made = []
    for nm, en, rot, col in (("_sun", sun, (42, 0, 215), (1.0, 0.93, 0.8)),
                             ("_fill", fill, (60, 0, 150), (0.8, 0.86, 1.0))):
        if nm in bpy.data.objects:
            continue
        L = bpy.data.lights.new(nm, "SUN")
        L.energy = en
        L.color = col
        L.angle = math.radians(8)
        o = bpy.data.objects.new(nm, L)
        sc.collection.objects.link(o)
        o.rotation_euler = tuple(math.radians(a) for a in rot)
        made.append(o)
    return made


def make_plane(name, size, loc, rot, mat):
    bpy.ops.mesh.primitive_plane_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = (size[0], size[1], 1)
    o.data.materials.append(mat)
    return o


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


def _img_to_np(img):
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    return px.reshape(h, w, 4)


def save_png(srgb, path):
    h, w = srgb.shape[:2]
    img = bpy.data.images.new(os.path.basename(path)[:-4], w, h, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    rgba = np.concatenate([srgb, np.ones((h, w, 1))], axis=2).astype(np.float32)
    img.pixels.foreach_set(rgba.ravel())
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)

# ----------------------------------------------------------------- per-group sheet

# tiles: (azimuth from +X toward +Y: 90 = straight in front, elevation, which meshes are lit)
TILES = {
    "floor": [("3q", 58, 26, ()), ("front", 90, 10, ()), ("top", 92, 64, ())],
    "wall": [("3q", 60, 12, ()), ("front", 90, 3, ())],
}
GROUP_TILES = {
    "SunStele": [("3q", 58, 20, ()), ("front", 90, 8, ()),
                 ("front_lit", 90, 8, ("SunStele_Glyph1", "SunStele_Glyph5", "SunStele_Glyph9"))],
    "SunRays_Wall": [("3q", 62, 12, ()), ("front", 90, 3, ()),
                     ("front_lit", 90, 3, ("SunRay1", "SunRay2", "SunRay3", "SunRay4"))],
    "FloorPlate_Red": [("3q", 58, 26, ()), ("eye", 90, 22, ()), ("top", 92, 80, ())],
}


def render_group(group, pivot, obs, path, res=720):
    sc = bpy.context.scene
    made = lights()
    lo = Vector([min(min(v.co[i] for v in o.data.vertices) for o in obs) for i in range(3)])
    hi = Vector([max(max(v.co[i] for v in o.data.vertices) for o in obs) for i in range(3)])
    c = (lo + hi) / 2
    ext = hi - lo
    big = max(ext) + 6.0
    props = []
    if pivot == "wall":
        props.append(make_plane("_bd", (big * 3, big * 3), (c.x, lo.y - 0.004, c.z), (math.radians(90), 0, 0),
                                sandstone_wall()))
        props.append(make_plane("_fl", (big * 3, big * 3), (c.x, c.y + big, lo.z - 1.5), (0, 0, 0), pavers()))
    else:
        props.append(make_plane("_bd", (big * 3, big * 3), (c.x, c.y, -0.004), (0, 0, 0), pavers()))
        props.append(make_plane("_bd2", (big * 3, big * 2), (c.x, lo.y - 3.0, c.z + big * 0.5),
                                (math.radians(90), 0, 0), sandstone_wall()))
    keep = set(obs) | set(props)
    hidden = {}
    for o in sc.objects:
        if o.type == "MESH":
            hidden[o.name] = o.hide_render
            o.hide_render = o not in keep
    saved = {o.name: list(o.data.materials) for o in obs}
    for o in obs:
        if o.name.endswith("_Glass") or o.name == "Incubator_Glass":
            o.data.materials.clear()
            o.data.materials.append(glass_material())
    cam_d = bpy.data.cameras.new("_cam")
    cam_d.lens = 50
    cam = bpy.data.objects.new("_cam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_x = sc.render.resolution_y = res
    rad = ext.length / 2 * 1.12
    tiles = []
    tmp = os.path.join(os.path.dirname(path), "_tmp_%d.png" % os.getpid())
    for name, az, el, lit in GROUP_TILES.get(group, TILES.get(pivot, TILES["floor"])):
        for o in obs:
            if o.name in lit:
                o.data.materials.clear()
                o.data.materials.append(lit_material())
        dist = rad / math.tan(math.radians(36) / 2) * 1.05
        a, e = math.radians(az), math.radians(el)
        cam.location = c + Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) * dist
        cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(tmp, check_existing=False)
        tiles.append(_img_to_np(im)[..., :3].copy())
        bpy.data.images.remove(im)
        for o in obs:
            if o.name in lit:
                o.data.materials.clear()
                for m in saved[o.name]:
                    o.data.materials.append(m)
    os.remove(tmp)
    save_png(np.concatenate(tiles, axis=1), path)
    for o in obs:
        o.data.materials.clear()
        for m in saved[o.name]:
            o.data.materials.append(m)
    bpy.data.objects.remove(cam)
    for o in props + made:
        bpy.data.objects.remove(o)
    for o in sc.objects:
        if o.name in hidden:
            o.hide_render = hidden[o.name]
    print("RENDERED", group, path)

# ----------------------------------------------------------------- round trip loader

_cache = {}


def load_group(group):
    """The exported group, re-imported: {mesh name: object}, transforms baked, the RAW atlas
    bound (glass: the see-through review material). Each call links fresh copies."""
    if group not in _cache:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=os.path.join(KIT, group, group + ".fbx"))
        new = [o for o in bpy.data.objects if o not in before]
        got = {}
        for o in new:
            if o.type != "MESH":
                continue
            o.data.transform(o.matrix_world)
            o.matrix_world.identity()
            o.parent = None
            o.data.materials.clear()
            o.data.materials.append(glass_material() if o.name.endswith("_Glass") else raw_material())
            o.hide_render = o.hide_viewport = True
            got[o.name.split(".")[0]] = o
        for o in new:
            if o.type != "MESH":
                bpy.data.objects.remove(o)
        _cache[group] = got
        print("LOADED", group, sorted(got))
    out = {}
    for n, src in _cache[group].items():
        o = src.copy()
        o.data = src.data
        bpy.context.scene.collection.objects.link(o)
        o.hide_render = o.hide_viewport = False
        out[n] = o
    return out


def place(objs, loc=(0, 0, 0), rz=0.0, scale=1.0):
    for o in objs.values():
        o.location = loc
        o.rotation_euler = (0, 0, math.radians(rz))
        o.scale = (scale, scale, scale)
    return objs


def light_up(objs, names):
    for n in names:
        o = objs[n]
        o.data = o.data.copy()
        o.data.materials.clear()
        o.data.materials.append(lit_material())


def figure(x, y, z=0.0, rz=0.0):
    """Blocky R15-like stand-in, 5.2 studs to the head top (legs 2, torso 2, head 1.2):
    a scale marker, not a rig."""
    skin = flat_mat("fig_skin", "#E8C9A4", 0.8)
    shirt = flat_mat("fig_shirt", "#3C6FD0", 0.8)
    pants = flat_mat("fig_pants", "#2A2F4A", 0.8)
    ca, sa = math.cos(math.radians(rz)), math.sin(math.radians(rz))
    for (sx, sy, sz, cx, cz, mat) in ((0.9, 0.9, 2, -0.5, 1, pants), (0.9, 0.9, 2, 0.5, 1, pants),
                                      (2, 1, 2, 0, 3, shirt), (0.9, 0.9, 2, -1.5, 3, skin),
                                      (0.9, 0.9, 2, 1.5, 3, skin), (1.2, 1.2, 1.2, 0, 4.6, skin)):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x + cx * ca, y + cx * sa, z + cz))
        b = bpy.context.active_object
        b.scale = (sx, sy, sz)
        b.rotation_euler = (0, 0, math.radians(rz))
        b.data.materials.append(mat)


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
