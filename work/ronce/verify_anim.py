import bpy, sys, os, json
glb = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
acts = {}
for a in bpy.data.actions:
    acts[a.name] = [round(a.frame_range[0]), round(a.frame_range[1])]
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
print("ANIM_REPORT " + json.dumps({"actions": acts, "meshes": len(meshes), "bytes": os.path.getsize(glb),
      "extras": [o.name for o in bpy.data.objects if o.name.startswith(("Tele", "Arena"))]}))
