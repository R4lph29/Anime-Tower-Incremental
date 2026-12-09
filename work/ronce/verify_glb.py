"""Reopen Ronce_Zone01.glb in an empty scene and report what arrived."""
import bpy, sys, os, json
from mathutils import Vector

glb = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
bpy.context.view_layer.update()
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
for o in meshes:
    for v in o.data.vertices:
        w = o.matrix_world @ v.co
        for i in range(3):
            lo[i], hi[i] = min(lo[i], w[i]), max(hi[i], w[i])


def ext(prefix, axis, fn):
    return round(fn(fn((o.matrix_world @ v.co)[axis] for v in o.data.vertices) for o in meshes if o.name.startswith(prefix)), 4)


imgs = [{"name": i.name, "size": list(i.size), "packed": i.packed_file is not None,
         "bytes": i.packed_file.size if i.packed_file else 0} for i in bpy.data.images if i.size[0]]
tex_mats = sorted(m.name for m in bpy.data.materials if m.node_tree and any(n.type == "TEX_IMAGE" and n.image for n in m.node_tree.nodes))
report = {
    "file_bytes": os.path.getsize(glb),
    "objects": len(bpy.data.objects), "meshes": len(meshes),
    "empties": sum(o.type == "EMPTY" for o in bpy.data.objects),
    "non_character_objects": [o.name for o in bpy.data.objects if o.type in ("CAMERA", "LIGHT") or "Plinth" in o.name or "Avatar" in o.name],
    "tris": sum(len(p.vertices) - 2 for o in meshes for p in o.data.polygons),
    "min": [round(v, 4) for v in lo], "max": [round(v, 4) for v in hi],
    "height": round(hi.z - lo.z, 4),
    "nose_tip_y": ext("Ronce_Nose_Step", 1, min), "hair_back_y": ext("Ronce_Hair_Back", 1, max),
    "sole_L_min_z": ext("Ronce_Leg_L_Sole", 2, min), "sole_R_min_z": ext("Ronce_Leg_R_Sole", 2, min),
    "arm_L_fist_x": ext("Ronce_Arm_L_Fist", 0, max), "arm_R_fist_x": ext("Ronce_Arm_R_Fist", 0, min),
    "materials": sorted(m.name for m in bpy.data.materials), "textured_materials": tex_mats,
    "images": imgs, "meshes_without_uv": [o.name for o in meshes if not o.data.uv_layers],
    "meshes_without_material": [o.name for o in meshes if not o.data.materials],
}
print("GLB_REPORT " + json.dumps(report))
with open(os.path.join(os.path.dirname(glb), "report_glb_roundtrip.json"), "w") as fh:
    json.dump(report, fh, indent=1)
