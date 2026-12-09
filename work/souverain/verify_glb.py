"""Reopen Souverain_des_Dunes.glb in an empty scene and report what arrived."""
import bpy, sys, os, json
from mathutils import Vector

glb = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
bpy.context.view_layer.update()
meshes = [o for o in bpy.data.objects if o.type == "MESH"]


def ext(frag, axis, fn):
    return round(fn(fn((o.matrix_world @ v.co)[axis] for v in o.data.vertices) for o in meshes if frag in o.name), 4)


lo = [ext("", i, min) for i in range(3)]
hi = [ext("", i, max) for i in range(3)]
report = {
    "file_bytes": os.path.getsize(glb), "meshes": len(meshes),
    "empties": sum(o.type == "EMPTY" for o in bpy.data.objects),
    "non_character_objects": [o.name for o in bpy.data.objects if o.type in ("CAMERA", "LIGHT") or "Plinth" in o.name or "Avatar" in o.name],
    "tris": sum(len(p.vertices) - 2 for o in meshes for p in o.data.polygons),
    "min": lo, "max": hi, "height": round(hi[2] - lo[2], 4),
    "faces_minus_y_nose_tip_y": ext("Head_NoseTip", 1, min), "hair_back_y": ext("Hair_Back", 1, max),
    "hook_min_x": ext("Hook_Blade", 0, min), "right_hand_max_x": ext("Arm_R_Hand", 0, max),
    "sole_L_min_z": ext("Leg_L_Sole", 2, min), "sole_R_min_z": ext("Leg_R_Sole", 2, min),
    "coat_min_z": ext("Coat_", 2, min),
    "materials": sorted(m.name for m in bpy.data.materials),
    "textured_materials": sorted(m.name for m in bpy.data.materials if m.node_tree and any(n.type == "TEX_IMAGE" and n.image for n in m.node_tree.nodes)),
    "images": [{"name": i.name, "size": list(i.size), "packed": i.packed_file is not None} for i in bpy.data.images if i.size[0]],
    "meshes_without_uv": [o.name for o in meshes if not o.data.uv_layers],
    "meshes_without_material": [o.name for o in meshes if not o.data.materials],
}
print("GLB_REPORT " + json.dumps(report))
with open(os.path.join(os.path.dirname(glb), "report_glb_roundtrip.json"), "w") as fh:
    json.dump(report, fh, indent=1)
