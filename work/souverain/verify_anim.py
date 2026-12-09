import bpy, sys, os, json
glb = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
tracks = {}
for ob in bpy.data.objects:
    if ob.animation_data:
        for t in ob.animation_data.nla_tracks:
            tracks.setdefault(t.name, []).append(ob.name)
print("ANIM_REPORT " + json.dumps({"tracks": {k: len(v) for k, v in sorted(tracks.items())},
      "meshes": sum(o.type == "MESH" for o in bpy.data.objects), "actions": len(bpy.data.actions)}))
