"""Generate the roblox-map spec for the tower stair room.

Frame: room-local. Origin = centre of the room floor, y = 0 is the floor top.
In Studio the same frame is `Workspace["Piece carree"].Sol.CFrame * CFrame.new(0, 0.25, 0)`.
The entrance is on the -Z wall, the door gap spans x in [-20, 20] up to y = 75.25.

Run:  python gen_tower_room.py   -> writes tower_room.json next to this file.
The numbers below are the single source for the spec AND for the Studio build
(tower_room_build.lua reads the same constants).
"""
import json
import os

HALF = 63.0        # inner half size of the room
WALL_H = 689.5     # wall height above the floor
WALL_T = 3.0
W = 10.0           # stair width
L = 12.0           # corner landing size
RUN = 3.4          # tread depth
RISE = 1.5         # tread rise (stock auto-step is 2.0)
NSTEP = 30         # treads per wall
RUNS = 15          # wall runs (3.75 turns)
SLAB = 2.5         # tread / landing thickness
DOOR_HALF = 20.0   # entrance gap half width
DOOR_H = 75.25     # entrance gap height

CORNERS = [(-1, -1), (-1, 1), (1, 1), (1, -1)]  # (x sign, z sign), walked in order


def corner(k):
    return CORNERS[k % 4]


def build():
    parts = []

    def add(pid, size, pos, roles, **kw):
        p = {"id": pid, "size": [round(v, 3) for v in size],
             "pos": [round(v, 3) for v in pos], "roles": roles}
        p.update(kw)
        parts.append(p)

    # floor and walls
    add("Floor", (132, 0.5, 132), (0, -0.25, 0), ["arena_floor"])
    o = HALF + WALL_T / 2
    add("WallBack", (132, WALL_H, WALL_T), (0, WALL_H / 2, o), ["wall"], barrier=True)
    add("WallLeft", (WALL_T, WALL_H, 126), (-o, WALL_H / 2, 0), ["wall"], barrier=True)
    add("WallRight", (WALL_T, WALL_H, 126), (o, WALL_H / 2, 0), ["wall"], barrier=True)
    side = 66 - DOOR_HALF
    add("WallEntryA", (side, WALL_H, WALL_T), (-(DOOR_HALF + side / 2), WALL_H / 2, -o), ["wall"], barrier=True)
    add("WallEntryB", (side, WALL_H, WALL_T), (DOOR_HALF + side / 2, WALL_H / 2, -o), ["wall"], barrier=True)
    add("WallEntryTop", (2 * DOOR_HALF, WALL_H - DOOR_H, WALL_T),
        (0, DOOR_H + (WALL_H - DOOR_H) / 2, -o), ["wall"], barrier=True)

    for k in range(RUNS):
        ax, az = corner(k)
        bx, bz = corner(k + 1)
        dx, dz = (bx - ax) / 2, (bz - az) / 2            # travel direction
        fx, fz = (ax + bx) / 2 * (HALF - W / 2), (az + bz) / 2 * (HALF - W / 2)
        base = k * NSTEP * RISE
        for i in range(1, NSTEP + 1):
            t = -(HALF - L) + (i - 0.5) * RUN
            top = base + i * RISE
            size = (W, SLAB, RUN) if dx == 0 else (RUN, SLAB, W)
            add(f"S{k:02d}_{i:02d}", size, (fx + dx * t, top - SLAB / 2, fz + dz * t),
                ["stair", "core_access"])
        top_l = base + NSTEP * RISE
        cx, cz = bx * (HALF - L / 2), bz * (HALF - L / 2)
        add(f"L{k + 1:02d}", (L, SLAB, L), (cx, top_l - SLAB / 2, cz), ["landing", "core_access"])
        # decorative door on the wall the run arrives at
        size = (8, 12, 0.6) if dx == 0 else (0.6, 12, 8)
        add(f"Door{k + 1:02d}", size,
            (cx + dx * (L / 2 - 0.35), top_l + 6, cz + dz * (L / 2 - 0.35)),
            ["prop"], decor=True)

    spec = {
        "_what": "Tower stair room: a square shaft with a stair spiralling up its four walls, "
                 "a landing and a decorative door in every corner. Room-local frame.",
        "name": "TowerRoom",
        "profile": "default",
        "ground_is_parts": "interior of a built tower: the floor is a man-made room floor, not landscape",
        "parts_are_deliberate": "greybox of an interior stair shaft; steps, landings and doors are plain boxes",
        "open_edges": "the room is walled 690 studs high on all four sides; the only opening is the "
                      "entrance door, which leads to the tower's own entrance corridor",
        "volume": {"bounds": [[-64.5, -10, -64.5], [64.5, 700, 64.5]], "killPlane": -40,
                   "ringOutOffset": 10, "lift": 0},
        "parts": parts,
        "spawns": [[0, 3, -40]],
        "intent": {
            "reachable": ["Floor", "S*", "L*"],
            "transit": [],
            "reachableOnlyBy": {},
            "ringOut": {"counterplay": "none", "minWindow": 0.0, "from": ["Floor"]},
        },
        "sightlines": {"minClearFraction": 0.0, "maxClearFraction": 1.0},
    }
    return spec


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "tower_room.json")
    with open(out, "w", encoding="utf-8") as f:
        json.dump(build(), f, indent=1)
    print("wrote", out, "parts:", len(build()["parts"]))
