"""The two pages of the chest room (The Smuggler's Chest), rules 10, 86, 101, 117.

Writes ui/LootBoard.json and ui/BonusBoard.json (roblox-ui specs). Laid out on
the fossil page references (docs/reference/jungle-sim/04 to 12): a dark
translucent page, one big coloured title, a white subtitle, clear rows that
fill the width (name in its rarity colour on the left, odds in the middle,
count or MAX on the right), a big footer. Our names, our art.

The names are the contract of QuaisChestsController (LootTitle, Strikes,
StrikesPill, MoneyPerHit, Row/Name/Odds/State 1..10; BonusTitle, FindsHead,
TreeHead, BFooter, BName/BValue 1..7). The bonus page shows three rows
(ChestBoard.bonusLines): rows 4 to 7 and TreeHead ship hidden in `Spare`.

Build (writes the specs, builds them with the roblox-ui skill into <out>, then
installs the two .model.json in src/client/QuaisUi/Screens):
  python ui/chest_pages.py --build <out dir>
Text outlines: the builder emits every UIStroke with ApplyStrokeMode Border,
which on a TextLabel draws a box round the label (dark frames round each
column in Studio) instead of an outline round the letters. The install step
turns the strokes of TextLabels into Contextual (the letters' outline).
"""
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
W, H = 630, 910
THEME = "quais.board.theme.json"
ROW_W = W - 36  # rows run 18 px from each edge


def label(name, pos, size, align, colour, scale, stroke=2, anchor=(0, 0), samples=None, **extra):
    out = {
        "type": "label",
        "name": name,
        "text": "<unbound>",
        "samples": samples or [],
        "pos": list(pos),
        "size": list(size),
        "align": align,
        "textColour": colour,
        "textScale": scale,
        "textStroke": stroke,
        "anchor": list(anchor),
    }
    out.update(extra)
    return out


def header(title_name, title_samples, sub_name, sub_samples, sub_frame=None):
    title = label(
        title_name, (0.5, 0, 0, 12), (1, -36, 0, 92), "center", "gold", 0.86, 3, (0.5, 0), title_samples
    )
    sub = label(sub_name, (0.5, 0, 0.5, 0), (1, 0, 1, 0), "center", "onDark", 0.8, 2, (0.5, 0.5), sub_samples)
    holder = {
        "type": "frame",
        "name": sub_frame or f"{sub_name}Band",
        "transparent": True,
        "pos": [0.5, 0, 0, 108],
        "size": [1, -36, 0, 52],
        "anchor": [0.5, 0],
        "children": [sub],
    }
    rule = {
        "type": "frame",
        "name": "Rule",
        "colour": "gold",
        "alpha": 0.55,
        "outline": False,
        "corner": 0.5,
        "pos": [0.5, 0, 0, 168],
        "size": [1, -96, 0, 3],
        "anchor": [0.5, 0],
    }
    return [title, holder, rule]


def page(name, what, children):
    return {
        "_what": what,
        "name": name,
        "theme": THEME,
        "resolution": [W, H],
        "kind": "hud",
        "displayOrder": 4,
        "children": [
            {
                "type": "panel",
                "name": "Board",
                "colour": "board",
                "alpha": 0.08,
                "corner": 0.05,
                "pos": [0, 0, 0, 0],
                "size": [1, 0, 1, 0],
                "children": children,
            }
        ],
    }


def stripe(name, y, h, visible_band, children, visible=True):
    row = {
        "type": "frame",
        "name": name,
        "pos": [0, 18, 0, y],
        "size": [0, ROW_W, 0, h],
        "children": children,
    }
    if visible_band:
        row.update({"colour": "stripe", "alpha": 0.78, "outline": False, "corner": 0.22})
    else:
        row["transparent"] = True
    if not visible:
        row["visible"] = False
    return row


ITEM_SAMPLES = [
    "Bent Nail",
    "Midnight Pearl",
    "Smuggler's Compass",
    "Cracked Spyglass",
]


def loot():
    kids = header(
        "LootTitle",
        ["Smuggler's Chest"],
        "Strikes",
        ["99.9K chests broken"],
        "StrikesPill",
    )
    top, step, h = 182, 60, 52
    for i in range(1, 11):
        y = top + (i - 1) * step
        kids.append(
            stripe(
                f"Row{i}",
                y,
                h,
                i % 2 == 1,
                [
                    label(f"Name{i}", (0, 14, 0.5, 0), (0, 304, 0, 50), "left", "onDark", 0.84, 2, (0, 0.5), ITEM_SAMPLES),
                    label(f"Odds{i}", (0, 326, 0.5, 0), (0, 132, 0, 44), "center", "odds", 0.78, 2, (0, 0.5), ["Common", "1/250K"]),
                    label(f"State{i}", (1, -14, 0.5, 0), (0, 114, 0, 50), "right", "green", 0.84, 2, (1, 0.5), ["MAX", "99/99"]),
                ],
            )
        )
    kids.append(
        {
            "type": "frame",
            "name": "MoneyBand",
            "transparent": True,
            "pos": [0.5, 0, 0, 796],
            "size": [1, -36, 0, 96],
            "anchor": [0.5, 0],
            "children": [
                label("MoneyPerHit", (0.5, 0, 0.5, 0), (1, 0, 1, 0), "center", "green", 0.72, 3, (0.5, 0.5), ["999.9K money per hit"])
            ],
        }
    )
    return page(
        "LootBoard",
        "The loot page of The Smuggler's Chest (rules 10, 86, 101, 117): a portrait page, 7 x 10.11 studs, drawn at 630 x 910 on a SurfaceGui over Workspace.Quais.Den.BoardSupport_den. Built on the fossil pages (jungle-sim 04 to 12): big title, chests broken, a rule, ten clear rows (name in its rarity colour, odds, count or MAX), a big green money-per-hit footer. Generated by ui/chest_pages.py.",
        kids,
    )


def bonus():
    kids = header("BonusTitle", ["Chest Bonuses"], "FindsHead", ["From your chest finds"])
    top, step, h = 196, 176, 160
    for i in range(1, 4):
        y = top + (i - 1) * step
        kids.append(
            stripe(
                f"BRow{i}",
                y,
                h,
                True,
                [
                    label(f"BName{i}", (0, 22, 0.5, 0), (0, 300, 0, 76), "left", "onDark", 0.86, 2, (0, 0.5), ["Money/s", "Jetons"]),
                    label(f"BValue{i}", (1, -22, 0.5, 0), (0, 236, 0, 110), "right", "gold", 0.86, 3, (1, 0.5), ["x12.75"]),
                ],
            )
        )
    # rows 4 to 7 and the old tree heading: kept for the controller's names,
    # shipped hidden (the page shows the three totals of the finds only)
    spare = []
    for i in range(4, 8):
        spare.append(
            {
                "type": "frame",
                "name": f"BRow{i}",
                "transparent": True,
                "pos": [0, 0, 0, (i - 4) * 48],
                "size": [1, 0, 0, 36],
                "children": [
                    label(f"BName{i}", (0, 0, 0, 0), (0.55, 0, 1, 0), "left", "onDark", 0.8, 2),
                    label(f"BValue{i}", (1, 0, 0, 0), (0.35, 0, 1, 0), "right", "gold", 0.8, 2, (1, 0)),
                ],
            }
        )
    spare.append(label("TreeHead", (0, 0, 0, 192), (1, 0, 0, 36), "center", "gold", 0.8, 2))
    kids.append(
        {
            "type": "frame",
            "name": "Spare",
            "transparent": True,
            "visible": False,
            "overhang": True,
            "pos": [0, 0, 0, 0],
            "size": [0, 400, 0, 240],
            "children": spare,
        }
    )
    kids.append(
        label(
            "BFooter",
            (0.5, 0, 0, 736),
            (1, -60, 0, 140),
            "center",
            "onDark",
            0.36,
            2,
            (0.5, 0),
            ["Every item found raises these totals"],
            wrap=True,
        )
    )
    return page(
        "BonusBoard",
        "The bonus page of The Smuggler's Chest (rules 10, 101, 117): a portrait page, 7 x 10.11 studs, drawn at 630 x 910 on a SurfaceGui over BonusSupport_den. Same look as the loot page: big title, a subtitle, a rule, three big rows (the totals the chest finds give: Money/s, Luck, Jetons), a small footer. Generated by ui/chest_pages.py.",
        kids,
    )


def text_strokes_contextual(node, parent_class=None):
    """A UIStroke directly under a TextLabel outlines the letters."""
    if node.get("className") == "UIStroke" and parent_class == "TextLabel":
        node.setdefault("properties", {})["ApplyStrokeMode"] = "Contextual"
    for child in node.get("children", []):
        text_strokes_contextual(child, node.get("className"))


def build(out_dir):
    builder = Path.home() / ".claude/skills/roblox-ui/scripts/ui_build.py"
    screens = HERE.parent / "src/client/QuaisUi/Screens"
    for name in ("LootBoard", "BonusBoard"):
        subprocess.run([sys.executable, str(builder), str(HERE / f"{name}.json"), "--out", str(out_dir)], check=True)
        model = json.loads((Path(out_dir) / f"{name}.model.json").read_text(encoding="utf-8"))
        text_strokes_contextual(model)
        target = screens / f"{name}.model.json"
        target.write_text(json.dumps(model, indent=2) + "\n", encoding="utf-8", newline="\n")
        print("installed", target)


if __name__ == "__main__":
    for spec in (loot(), bonus()):
        path = HERE / f"{spec['name']}.json"
        path.write_text(json.dumps(spec, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
        print("wrote", path)
    if len(sys.argv) > 2 and sys.argv[1] == "--build":
        build(sys.argv[2])
