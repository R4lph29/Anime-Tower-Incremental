"""lineup_render.py -- every Helion gameplay prop, RE-IMPORTED from its exported .fbx (a round
trip), side by side with a 5-stud figure, the wall props on a back wall.

    powershell -File run.ps1 -Script lineup_render.py      -> renders/lineup.png

Left to right as seen: figure, incubator running (tornado inside, glass see-through),
incubator locked (cover on), floor plate, tornado alone, with the upgrade board on the wall
behind. (The stele and the wall sun were dropped with room 121.)
"""
import bpy, os, sys, json, math
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_lib as RL  # noqa: E402

KIT = RL.KIT


def report(g):
    with open(os.path.join(KIT, g, "build_report.json")) as f:
        return json.load(f)


def spot(g, name):
    return Vector(report(g)["spots_blender"][name]["at"])


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    RL.lights(sun=3.2, fill=0.9)
    WALL_Y = -7.0
    RL.make_plane("_floor", (90, 40), (0, 0, 0), (0, 0, 0), RL.pavers())
    RL.make_plane("_wall", (90, 40), (0, WALL_Y, 20), (math.radians(90), 0, 0), RL.sandstone_wall())
    # viewer's left is +X: lay the row out from +X to -X
    RL.figure(23.0, 1.5, rz=0)
    inc = RL.place(RL.load_group("Incubator"), (18.0, 0, 0))
    t_at = Vector((18.0, 0, 0)) + spot("Incubator", "TornadoSpot")
    RL.place(RL.load_group("SandTornado"), tuple(t_at))
    RL.place(RL.load_group("Incubator"), (11.0, 0, 0))
    RL.place(RL.load_group("Incubator_Cover"), (11.0, 0, 0))
    RL.place(RL.load_group("FloorPlate_Red"), (4.0, 0.5, 0))
    RL.place(RL.load_group("SandTornado"), (-2.0, 0, 0))
    # wall props: their origin is the back centre, on the wall plane
    b = report("UpgradeBoard_Sun")
    RL.place(RL.load_group("UpgradeBoard_Sun"), (14.0, WALL_Y, 10.5 - b["bbox_min_blender"][2]))
    for txt, x in (("Incubator", 18.0), ("+ Cover", 11.0), ("FloorPlate_Red", 4.0), ("SandTornado", -2.0)):
        RL.text(txt, (x, 5.2, 0.02), size=0.75)
    sc.render.resolution_x, sc.render.resolution_y = 1800, 1000
    RL.camera((10.0, 38.0, 11.5), (10.0, -2.0, 6.0), lens=36)
    sc.render.filepath = os.path.join(KIT, "renders", "lineup.png")
    bpy.ops.render.render(write_still=True)
    print("LINEUP", sc.render.filepath)


main()
