"""Reopen Desert_Merchant.glb in an empty scene and report what arrived.

Run: blender --background --factory-startup --python verify_glb.py -- Desert_Merchant.glb
Writes report_glb_roundtrip.json next to the GLB and prints CHECK lines (PASS/FAIL).
"""
import bpy, sys, os, json

glb = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
bpy.context.view_layer.update()
meshes = [o for o in bpy.data.objects if o.type == "MESH"]


def ext(frag, axis, fn):
    vals = [(o.matrix_world @ v.co)[axis] for o in meshes if frag in o.name for v in o.data.vertices]
    return round(fn(vals), 4) if vals else None


def emissive(m):
    if not m.node_tree:
        return 0.0
    for n in m.node_tree.nodes:
        if n.type == "BSDF_PRINCIPLED":
            col = n.inputs["Emission Color"].default_value
            return round(n.inputs["Emission Strength"].default_value * max(col[0], col[1], col[2]), 3)
    return 0.0


GROUPS = ["Hood", "Face", "Eye", "Torso", "Robe", "Arm_L", "Arm_R", "Hand_L", "Hand_R", "Belt", "Emblem", "Boot"]
lo = [ext("", i, min) for i in range(3)]
hi = [ext("", i, max) for i in range(3)]
report = {
    "file_bytes": os.path.getsize(glb), "meshes": len(meshes),
    "empties": sum(o.type == "EMPTY" for o in bpy.data.objects),
    "non_character_objects": [o.name for o in bpy.data.objects
                              if o.type in ("CAMERA", "LIGHT") or any(k in o.name for k in ("Plinth", "Avatar", "CHECK_", "Pad"))],
    "tris": sum(len(p.vertices) - 2 for o in meshes for p in o.data.polygons),
    "min": lo, "max": hi, "height": round(hi[2] - lo[2], 4), "width_x": round(hi[0] - lo[0], 4),
    "hood_width": round(ext("Hood_Shell", 0, max) - ext("Hood_Shell", 0, min), 4),
    "hood_tip_z": ext("Hood_Shell", 2, max), "hood_bottom_z": ext("Hood_Shell", 2, min),
    "shoulder_width": round(ext("Torso_CapeletEdge", 0, max) - ext("Torso_CapeletEdge", 0, min), 4),
    "sole_L_min_z": ext("Boot_L_Sole", 2, min), "sole_R_min_z": ext("Boot_R_Sole", 2, min),
    "robe_min_z": ext("Robe_", 2, min),
    "parts_per_group": {g: sum(g in o.name for o in meshes) for g in GROUPS},
    "materials": sorted(m.name for m in bpy.data.materials),
    "textured_materials": sorted(m.name for m in bpy.data.materials
                                 if m.node_tree and any(n.type == "TEX_IMAGE" and n.image for n in m.node_tree.nodes)),
    "emissive_materials": {m.name: emissive(m) for m in bpy.data.materials if emissive(m) > 0},
    "images": [{"name": i.name, "size": list(i.size), "packed": i.packed_file is not None} for i in bpy.data.images if i.size[0]],
    "meshes_without_uv": [o.name for o in meshes if not o.data.uv_layers],
    "meshes_without_material": [o.name for o in meshes if not o.data.materials],
}
checks = {
    "only_merchant_exported": not report["non_character_objects"],
    "tris_5k_10k": 5000 <= report["tris"] <= 10000,
    "height_5.5": abs(report["height"] - 5.5) < 0.02,
    # owner feedback 2026-12-09: slim figure, hood sized to the head and clearly narrower than the shoulders
    "width_slim_2.0_to_2.6": 2.0 <= report["width_x"] <= 2.6,
    "hood_1.2_to_1.6_and_narrower_than_shoulders": 1.2 <= report["hood_width"] <= 1.6
                                                   and report["hood_width"] < 0.8 * report["shoulder_width"],
    "soles_on_z0": report["sole_L_min_z"] is not None and abs(report["sole_L_min_z"]) < 0.005
                   and report["sole_R_min_z"] is not None and abs(report["sole_R_min_z"]) < 0.005,
    "eyes_emissive": any("eye" in k.lower() for k in report["emissive_materials"]),
    "all_meshes_uv_and_material": not report["meshes_without_uv"] and not report["meshes_without_material"],
    "every_group_present": all(v > 0 for v in report["parts_per_group"].values()),
}
report["checks"] = checks
for k, v in checks.items():
    print("CHECK", "PASS" if v else "FAIL", k)
print("GLB_REPORT " + json.dumps(report))
with open(os.path.join(os.path.dirname(glb), "report_glb_roundtrip.json"), "w") as fh:
    json.dump(report, fh, indent=1)
