"""context_render.py -- the props in the rooms they serve (re-imported .fbx, review stand-ins
for the room shell), each with a 5-stud figure, at a player's camera:

  renders/context_room110.png  the incubator room (concept 03): two rows of incubators either
                               side of the aisle facing it, their red plates beside them, the
                               two back ones locked under their covers, the upgrades board on
                               the back wall facing the entrance.
  renders/context_room121.png  the sun stele (concept 04): the stele on its dais, the sun on the
                               wall behind rising over it; glyphs 1-4 bought, so rays 1-4 lit.

    powershell -File run.ps1 -Script context_render.py
"""
import bpy, os, sys, json, math
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_lib as RL  # noqa: E402

KIT = RL.KIT


def report(g):
    with open(os.path.join(KIT, g, "build_report.json")) as f:
        return json.load(f)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    RL._cache.clear()


def shoot(path, cam, target, lens, res=(1600, 900)):
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = res
    RL.camera(cam, target, lens=lens)
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("CONTEXT", path)


def room110():
    reset()
    RL.lights(world="#8A7458", sun=3.0, fill=0.9)
    BACK = -24.0
    RL.make_plane("_floor", (60, 70), (0, -6, 0), (0, 0, 0), RL.pavers())
    RL.make_plane("_back", (60, 30), (0, BACK, 15), (math.radians(90), 0, 0), RL.sandstone_wall())
    for sx in (1, -1):
        RL.make_plane("_side", (70, 30), (sx * 17, -6, 15), (math.radians(90), 0, math.radians(90)),
                      RL.sandstone_wall())
    t_spot = Vector(report("Incubator")["spots_blender"]["TornadoSpot"]["at"])
    # left row (viewer's left = +X) faces -X, the right row faces +X: fronts to the aisle
    for sx in (1, -1):
        rz = 90.0 * sx
        for k, y in enumerate((-2.0, -10.0, -18.0)):
            at = Vector((sx * 9.0, y, 0.0))
            RL.place(RL.load_group("Incubator"), tuple(at), rz=rz)
            if k == 2:
                RL.place(RL.load_group("Incubator_Cover"), tuple(at), rz=rz)
                continue
            tw = Matrix.Rotation(math.radians(rz), 4, "Z") @ t_spot
            RL.place(RL.load_group("SandTornado"), tuple(at + tw), rz=rz * 0.7 + 25 * k)
            RL.place(RL.load_group("FloorPlate_Red"), (sx * 3.6, y + 3.4, 0.0))
    b = report("UpgradeBoard_Sun")
    RL.place(RL.load_group("UpgradeBoard_Sun"), (0.0, BACK, 7.0 - b["bbox_min_blender"][2]))
    RL.figure(-3.6, 1.4, rz=200)            # a player on the right row's first plate
    shoot(os.path.join(KIT, "renders", "context_room110.png"), (0.0, 20.0, 9.0), (0.0, -10.0, 5.0), 26)


room110()
# room121() was dropped with the Sun Stele room (its render is in _unused/renders/)
