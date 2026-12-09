"""Dimensioned top views of the three rooms sized in round 10 (rk-plan).

Draws, from the numbers of src/shared/Config/QuaisWorldLayout.luau (copied
below, measured in the Studio place), the crates room (E04), the titles room
(E07) and the boss arena (E06) with the rebirth room behind it: the room's
inner faces, its doorway, the play areas, boards, guides and spots, on an
8-stud grid, every width written in studs. World axes: x to the right, z down.

    python tools/plan/rooms_level_design.py [out.png]
"""
import sys
from PIL import Image, ImageDraw

SCALE = 6  # pixels per stud
GRID = 8

ROOMS = [
    {
        "title": "E04 The Crates (step 44): 81.8 x 68.0 inside, 22 high",
        "box": (5030.12, 5111.926, -82.172, -14.136),
        "door": ((5028.77, -50.86), "-x", 14),
        "areas": [("crate area 63.5 x 49.5 (80 slots, 7 apart)", (5071.02, -48.15, 63.5, 49.5), (222, 170, 90))],
        "signs": [
            ("guide", (5037.368, -16.757), 10, (0.032, -1.0)),
            ("room panel", (5052.746, -80.893), 20, (-0.032, 1.0)),
        ],
        "spots": [("boat", (5108.0, -20.0)), ("winch", (5108.8, -76.0))],
    },
    {
        "title": "E07 Titles (step 77): 68.0 x 58.8 inside, 22 high",
        "box": (4899.23, 4967.266, -45.01, 13.777),
        "door": ((4951.58, -46.36), "-z", 14),
        "areas": [("roll circle r 8", (4933.256, -15.238, 16, 16), (120, 60, 40))],
        "signs": [
            ("index 30 x 16.9", (4932.32, 13.597), 30, (0.032, -1.0)),
            ("upgrades 16 x 10.4", (4899.424, -16.335), 16, (1.0, 0.032)),
            ("guide", (4966.452, -36.173), 10, (-1.0, -0.032)),
            ("room panel", (4965.731, -13.944), 20, (-1.0, -0.032)),
        ],
        "spots": [("Robux stand", (4903.664, 2.552))],
    },
    {
        "title": "E06 Boss arena (step 88): 89.3 x 88.0 inside, 40 high; E06b rebirth 20 x 24",
        "box": (5030.12, 5119.426, -92.056, -4.01),
        "extra": (5119.99, 5139.99, -46.254, -22.241),
        "door": ((5028.77, -50.86), "-x", 14),
        "areas": [("duel circle", (5074.77, -48.03, 16, 16), (120, 60, 40)), ("boss 8 x 8", (5100.13, -47.239, 8, 8), (160, 50, 50))],
        "signs": [("guide", (5036.785, -6.771), 10, (0.032, -1.0)), ("rebirth panel", (5138.244, -33.998), 20, (-1.0, 0.0))],
        "spots": [("rebirth spot", (5129.484, -34.278))],
    },
]


def draw_room(room):
    x1, x2, z1, z2 = room["box"]
    ex = room.get("extra")
    right = max(x2, ex[1] if ex else x2)
    w = int((right - x1 + 30) * SCALE)
    h = int((z2 - z1 + 40) * SCALE)
    img = Image.new("RGB", (w, h), (250, 247, 240))
    d = ImageDraw.Draw(img)
    ox, oz = x1 - 15, z1 - 25

    def P(x, z):
        return ((x - ox) * SCALE, (z - oz) * SCALE)

    # 8-stud grid
    gx = x1 - (x1 % GRID)
    while gx < right + 15:
        d.line([P(gx, oz), P(gx, z2 + 15)], fill=(232, 228, 218))
        gx += GRID
    gz = z1 - (z1 % GRID)
    while gz < z2 + 15:
        d.line([P(ox, gz), P(right + 15, gz)], fill=(232, 228, 218))
        gz += GRID
    d.rectangle([P(x1, z1), P(x2, z2)], outline=(40, 40, 70), width=3)
    if ex:
        d.rectangle([P(ex[0], ex[2]), P(ex[1], ex[3])], outline=(40, 40, 70), width=3)
    for name, (cx, cz, sx, sz), col in room["areas"]:
        d.rectangle([P(cx - sx / 2, cz - sz / 2), P(cx + sx / 2, cz + sz / 2)], outline=col, width=2)
        d.text(P(cx - sx / 2 + 1, cz - sz / 2 + 1), name, fill=col)
    (dx, dz), face, width = room["door"]
    if face == "-x":
        d.line([P(dx, dz - width / 2), P(dx, dz + width / 2)], fill=(30, 160, 160), width=6)
    else:
        d.line([P(dx - width / 2, dz), P(dx + width / 2, dz)], fill=(30, 160, 160), width=6)
    d.text(P(dx + 1, dz + 1), f"doorway {width}", fill=(30, 120, 120))
    for name, (cx, cz), width, (fx, fz) in room["signs"]:
        ax, az = -fz, fx  # across the board
        a = P(cx - ax * width / 2, cz - az * width / 2)
        b = P(cx + ax * width / 2, cz + az * width / 2)
        d.line([a, b], fill=(20, 30, 60), width=4)
        d.line([P(cx, cz), P(cx + fx * 3, cz + fz * 3)], fill=(200, 120, 30), width=2)
        d.text(P(cx + fx * 3.5, cz + fz * 3.5), name, fill=(20, 30, 60))
    for name, (cx, cz) in room["spots"]:
        d.ellipse([P(cx - 1, cz - 1), P(cx + 1, cz + 1)], fill=(200, 60, 60))
        d.text(P(cx + 1.5, cz), name, fill=(150, 40, 40))
    d.text((8, 8), room["title"], fill=(0, 0, 0))
    d.text(P(x1, z2 + 3), f"x {x1} .. {x2} ({x2 - x1:.1f})   z {z1} .. {z2} ({z2 - z1:.1f})   grid 8 studs", fill=(0, 0, 0))
    return img


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "rooms_level_design.png"
    imgs = [draw_room(r) for r in ROOMS]
    w = sum(i.width for i in imgs) + 20 * (len(imgs) - 1)
    h = max(i.height for i in imgs)
    sheet = Image.new("RGB", (w, h), (255, 255, 255))
    x = 0
    for i in imgs:
        sheet.paste(i, (x, 0))
        x += i.width + 20
    sheet.save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main()
