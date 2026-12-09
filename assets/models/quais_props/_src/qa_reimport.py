"""Reopen every exported file and check what a consumer would see
(use-3d-software: "re-import into the target and look at it there";
uv-guided-texturing: "reopen the exported asset and check its UVs, assigned
textures and active material channels").

    blender -b --factory-startup -P qa_reimport.py -- Crate_Wood Bollard ...
Writes _qa/reimport.json.
"""
import bpy, sys, os, json, math

KIT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def clean():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def meshes():
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]


def measure(fmt):
    obs = meshes()
    out = dict(format=fmt, objects=len(obs))
    if not obs:
        out["error"] = "no mesh"
        return out
    ob = obs[0]
    me = ob.data
    me.calc_loop_triangles()
    pts = [ob.matrix_world @ v.co for v in me.vertices]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    out["tris"] = len(me.loop_triangles)
    out["dims_xyz_blender"] = [round(hi[i] - lo[i], 3) for i in range(3)]
    out["uv_layers"] = [u.name for u in me.uv_layers]
    out["materials"] = [m.name for m in me.materials if m]
    imgs = []
    for m in me.materials:
        if m and m.node_tree:
            for n in m.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image:
                    imgs.append(dict(name=os.path.basename(n.image.filepath or n.image.name),
                                     size=list(n.image.size), loaded=n.image.has_data or n.image.size[0] > 0))
    out["images"] = imgs
    # Blender's own UV overlap test on the re-imported mesh
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.context.scene.tool_settings.use_uv_select_sync = True
    bpy.ops.uv.select_all(action="DESELECT")
    bpy.ops.uv.select_overlap()
    bpy.ops.object.mode_set(mode="OBJECT")
    out["uv_overlap_faces"] = sum(1 for p in me.polygons if p.select)
    uv = me.uv_layers[0].data if me.uv_layers else []
    if len(uv):
        us = [d.uv[0] for d in uv]
        vs = [d.uv[1] for d in uv]
        out["uv_range"] = [round(min(us), 4), round(min(vs), 4), round(max(us), 4), round(max(vs), 4)]
    # the front: average normal of faces on the +Y half should face +Y in Blender
    return out


def main():
    names = sys.argv[sys.argv.index("--") + 1:]
    res = {}
    for n in names:
        d = os.path.join(KIT, n)
        r = {}
        clean()
        bpy.ops.import_scene.fbx(filepath=os.path.join(d, n + ".fbx"))
        r["fbx"] = measure("fbx")
        clean()
        bpy.ops.wm.obj_import(filepath=os.path.join(d, n + ".obj"), forward_axis="NEGATIVE_Z", up_axis="Y")
        r["obj"] = measure("obj")
        clean()
        bpy.ops.import_scene.gltf(filepath=os.path.join(d, n + ".glb"))
        r["glb"] = measure("glb")
        res[n] = r
        print("QA_REIMPORT", n, json.dumps({k: (v.get("tris"), v.get("dims_xyz_blender"), v.get("uv_overlap_faces"),
                                                 [i["name"] for i in v.get("images", [])]) for k, v in r.items()}))
    os.makedirs(os.path.join(KIT, "_qa"), exist_ok=True)
    with open(os.path.join(KIT, "_qa", "reimport.json"), "w") as f:
        json.dump(res, f, indent=2)


main()
