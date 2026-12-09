"""Reopen every exported file and check what a consumer would see
(use-3d-software: "re-import into the target and look at it there";
uv-guided-texturing: "reopen the exported asset and check its UVs, assigned
textures and active material channels"). Same checks as quais_props, plus the
pivot: the origin must sit where the manifest says (wall: back centre, ceiling:
top centre, floor: bottom centre).

    powershell -File run.ps1 -Script qa_reimport.py
Writes _qa/reimport.json.
"""
import bpy, sys, os, json

KIT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAMES = ["Banner_Wall", "WallLantern", "HangingLantern", "CeilingBeam", "BeamBracket", "FishingNet_Wall",
         "ShipWheel_Wall", "OarsCrossed", "BarnacleCluster_A", "BarnacleCluster_B", "BarnacleCluster_C",
         "SeaweedTuft", "CoralClump", "ShellCluster"]


def clean():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def meshes():
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]


def measure(fmt, pivot):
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
    out["bbox_min"] = [round(x, 3) for x in lo]
    out["bbox_max"] = [round(x, 3) for x in hi]
    # the pivot rule, in Blender axes (front +Y): wall -> x, z centred and y min = 0;
    # ceiling -> x, y centred and z max = 0; floor -> x, y centred and z min = 0
    c = [(lo[i] + hi[i]) / 2 for i in range(3)]
    tol = 0.01
    if pivot == "wall":
        ok = abs(c[0]) < tol and abs(c[2]) < tol and abs(lo[1]) < tol
    elif pivot == "ceiling":
        ok = abs(c[0]) < tol and abs(c[1]) < tol and abs(hi[2]) < tol
    else:
        ok = abs(c[0]) < tol and abs(c[1]) < tol and abs(lo[2]) < tol
    out["pivot_ok"] = bool(ok)
    out["uv_layers"] = [u.name for u in me.uv_layers]
    out["materials"] = [m.name for m in me.materials if m]
    imgs = []
    for m in me.materials:
        if m and m.node_tree:
            for n in m.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image:
                    imgs.append(dict(name=os.path.basename(n.image.filepath or n.image.name),
                                     size=list(n.image.size), loaded=bool(n.image.has_data or n.image.size[0] > 0)))
    out["images"] = imgs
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
    return out


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = argv or NAMES
    res = {}
    for n in names:
        d = os.path.join(KIT, n)
        piv = json.load(open(os.path.join(d, "build_report.json")))["pivot"]
        r = {}
        clean()
        bpy.ops.import_scene.fbx(filepath=os.path.join(d, n + ".fbx"))
        r["fbx"] = measure("fbx", piv)
        clean()
        bpy.ops.wm.obj_import(filepath=os.path.join(d, n + ".obj"), forward_axis="NEGATIVE_Z", up_axis="Y")
        r["obj"] = measure("obj", piv)
        clean()
        bpy.ops.import_scene.gltf(filepath=os.path.join(d, n + ".glb"))
        r["glb"] = measure("glb", piv)
        res[n] = r
        print("QA_REIMPORT", n, json.dumps({k: (v.get("tris"), v.get("dims_xyz_blender"), v.get("pivot_ok"),
                                                 v.get("uv_overlap_faces"), [i["name"] for i in v.get("images", [])])
                                            for k, v in r.items()}))
    clean()
    bpy.ops.import_scene.fbx(filepath=os.path.join(KIT, "BarnacleCluster_ABC", "BarnacleCluster_ABC.fbx"))
    res["BarnacleCluster_ABC"] = dict(objects=[o.name for o in meshes()],
                                      tris=sum(len(o.data.polygons) for o in meshes()))
    print("QA_REIMPORT BarnacleCluster_ABC", json.dumps(res["BarnacleCluster_ABC"]))
    os.makedirs(os.path.join(KIT, "_qa"), exist_ok=True)
    with open(os.path.join(KIT, "_qa", "reimport.json"), "w") as f:
        json.dump(res, f, indent=2)


main()
