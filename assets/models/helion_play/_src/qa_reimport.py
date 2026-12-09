"""Reopen every exported file (.fbx, .obj, .glb) of every group and check what a consumer
would see (adapted from quais_decor/_src/qa_reimport.py for multi-mesh groups):
  * every named mesh is there, with the triangle count the build wrote;
  * the group's bounding box matches build_report.json (axes, scale and origin in one go);
  * the pivot rule on the group's reference meshes (floor: x, y centred, z min 0; wall:
    x, z centred, y min 0; axis: z min 0 and the authored spin axis kept);
  * UV layers, the bound atlas image, UV overlap inside each mesh and across the group.

    powershell -File run.ps1 -Script qa_reimport.py      -> _qa/reimport.json
"""
import bpy, sys, os, json

KIT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GROUPS = ["Incubator", "Incubator_Cover", "FloorPlate_Red", "SandTornado", "UpgradeBoard_Sun"]
# SunStele and SunRays_Wall were dropped with room 121 (see _unused/)


def clean():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def meshes():
    return {o.name.split(".")[0]: o for o in bpy.context.scene.objects if o.type == "MESH"}


def bbox(obs):
    pts = [o.matrix_world @ v.co for o in obs for v in o.data.vertices]
    return [min(p[i] for p in pts) for i in range(3)], [max(p[i] for p in pts) for i in range(3)]


def overlap_faces(obs):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.context.scene.tool_settings.use_uv_select_sync = True
    bpy.ops.uv.select_all(action="DESELECT")
    bpy.ops.uv.select_overlap()
    bpy.ops.object.mode_set(mode="OBJECT")
    return sum(1 for o in obs for p in o.data.polygons if p.select)


def measure(fmt, rep):
    got = meshes()
    out = dict(format=fmt, meshes=sorted(got))
    want = {m["name"]: m for m in rep["meshes"]}
    out["missing"] = sorted(set(want) - set(got))
    out["extra"] = sorted(set(got) - set(want))
    if out["missing"]:
        return out
    obs = [got[n] for n in want]
    tri = {}
    for n in want:
        me = got[n].data
        me.calc_loop_triangles()
        tri[n] = len(me.loop_triangles)
    out["tris"] = sum(tri.values())
    out["tris_match_build"] = all(tri[n] == want[n]["tris"] for n in want)
    lo, hi = bbox(obs)
    out["bbox_min"] = [round(x, 3) for x in lo]
    out["bbox_max"] = [round(x, 3) for x in hi]
    out["dims_xyz_blender"] = [round(hi[i] - lo[i], 3) for i in range(3)]
    tol = 0.01
    out["bbox_matches_build"] = all(abs(lo[i] - rep["bbox_min_blender"][i]) < tol and
                                    abs(hi[i] - rep["bbox_max_blender"][i]) < tol for i in range(3))
    ref = [got[n] for n in rep["pivot_ref"] if n in got]
    out["pivot_ref"] = rep["pivot_ref"]
    if not ref:
        # the origin belongs to another group (the cover shares the incubator's): the bbox
        # check above already proves the mesh sits where the build put it
        out["pivot_ok"] = out["bbox_matches_build"]
        ref = None
    if ref is None:
        pass
    else:
        rl, rh = bbox(ref)
        c = [(rl[i] + rh[i]) / 2 for i in range(3)]
    if ref is None:
        pass
    elif rep["pivot"] == "wall":
        ok = abs(c[0]) < tol and abs(c[2]) < tol and abs(rl[1]) < tol
    elif rep["pivot"] == "axis":
        ok = abs(rl[2]) < tol
    else:
        ok = abs(c[0]) < tol and abs(c[1]) < tol and abs(rl[2]) < tol
    if ref is not None:
        out["pivot_ok"] = bool(ok)
    o0 = obs[0]
    out["uv_layers"] = [u.name for u in o0.data.uv_layers]
    imgs = set()
    for o in obs:
        for m in o.data.materials:
            if m and m.node_tree:
                for nd in m.node_tree.nodes:
                    if nd.type == "TEX_IMAGE" and nd.image:
                        imgs.add(os.path.basename(nd.image.filepath or nd.image.name))
    out["images"] = sorted(imgs)
    out["uv_overlap_faces_per_mesh"] = {n: overlap_faces([got[n]]) for n in want}
    out["uv_overlap_faces_group"] = overlap_faces(obs)
    uvr = [1e9, 1e9, -1e9, -1e9]
    for o in obs:
        for d in o.data.uv_layers[0].data:
            uvr = [min(uvr[0], d.uv[0]), min(uvr[1], d.uv[1]), max(uvr[2], d.uv[0]), max(uvr[3], d.uv[1])]
    out["uv_range"] = [round(x, 4) for x in uvr]
    return out


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    res = {}
    for g in argv or GROUPS:
        d = os.path.join(KIT, g)
        rep = json.load(open(os.path.join(d, "build_report.json")))
        r = {}
        clean()
        bpy.ops.import_scene.fbx(filepath=os.path.join(d, g + ".fbx"))
        r["fbx"] = measure("fbx", rep)
        clean()
        bpy.ops.wm.obj_import(filepath=os.path.join(d, g + ".obj"), forward_axis="NEGATIVE_Z", up_axis="Y")
        r["obj"] = measure("obj", rep)
        clean()
        bpy.ops.import_scene.gltf(filepath=os.path.join(d, g + ".glb"))
        r["glb"] = measure("glb", rep)
        res[g] = r
        print("QA_REIMPORT", g, json.dumps({k: (v.get("tris"), v.get("tris_match_build"), v.get("bbox_matches_build"),
                                                 v.get("pivot_ok"), v.get("uv_overlap_faces_group"),
                                                 v.get("missing"), v.get("images")) for k, v in r.items()}))
    os.makedirs(os.path.join(KIT, "_qa"), exist_ok=True)
    with open(os.path.join(KIT, "_qa", "reimport.json"), "w") as f:
        json.dump(res, f, indent=2)


main()
