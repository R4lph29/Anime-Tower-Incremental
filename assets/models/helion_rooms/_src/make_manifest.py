"""Write assets/models/helion_rooms/manifest.json from the build reports
(<Name>/build_report.json), the UV QA (_qa/uv.json) and the re-import QA
(_qa/reimport.json). Plain CPython, no Blender. (Copied from quais_decor/_src/make_manifest.py
and adapted to the Helion rooms set: every prop is a FLOOR prop.)

    python -I make_manifest.py

Axes: Blender (x, y, z) -> Roblox (x, z, -y). Blender +Y is the prop's front, so the
front faces Roblox -Z. Every offset below is in Roblox axes and studs.

Pivot: origin at the bottom centre (the base lies on the floor). A MeshPart imported in
Studio is centred on its bounding box, so each entry gives pivot_offset_from_bbox_centre:
set MeshPart.PivotOffset = CFrame.new(that vector) and the pivot lands on the floor point.
"""
import json, os

KIT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAMES = ["Chest_Sand", "Chest_Tomb", "Sarcophagus", "Scaffold_Wood", "GoldPile_S", "GoldPile_M", "GoldPile_L",
         "MarketStall", "Astrolabe", "GoldenDice_CardFan", "Throne_Sun", "Torch_Brass"]

ORIGIN = "bottom centre: the base lies on the floor, the prop's front faces Roblox -Z"

DECOR = dict(CanCollide=False, CanTouch=False, CanQuery=False, CollisionFidelity="Box",
             RenderFidelity="Automatic", CastShadow=True)
SOLID = dict(CanCollide=True, CanTouch=False, CanQuery=True, CollisionFidelity="Box",
             RenderFidelity="Automatic", CastShadow=True)
COLLISION = {
    # the big pieces block the player (a box hull is enough); the scatter does not
    "Chest_Sand": dict(SOLID, CanTouch=True, note="the dig reward: CanTouch/CanQuery on for the ProximityPrompt or touch "
                       "logic the game uses; swap the box hull for a hidden invisible part if needed"),
    "Chest_Tomb": dict(SOLID, CanTouch=True, note="as Chest_Sand"),
    "Sarcophagus": SOLID,
    "Scaffold_Wood": dict(SOLID, CollisionFidelity="Hull",
                          note="decor only, not built to be climbed: 2.2 studs of headroom on the deck"),
    "MarketStall": dict(SOLID, CollisionFidelity="Hull"),
    "Astrolabe": dict(SOLID, CollisionFidelity="Hull"),
    "Throne_Sun": dict(SOLID, CollisionFidelity="Hull"),
    "Torch_Brass": SOLID,
}

NOTES = {
    "Chest_Sand": ["Room 99 dig chest. Sits on or half in the sand pit. SparklePoint = top of the lid (a sparkle "
                   "ParticleEmitter, optional)."],
    "Chest_Tomb": ["Room 154, the rarer chest: indigo lapis, a gold 8-ray sun rising behind the scarab lock on the lid, "
                   "a gold frieze, a raised purple gem. A purple PointLight or sparkle at SparklePoint sells it further "
                   "(the concept glows); the mesh carries no glow."],
    "Sarcophagus": ["Room 154 niches: stand it in a niche or against the wall (the back is plain lapis). Our own "
                    "mask (no real or game character)."],
    "Scaffold_Wood": ["Room 99 dig scaffold: the jib and its pulley hang over the sand pit (the +X side in Blender, "
                      "Roblox +X). BasketPoint = the top of the sand in the hanging bucket."],
    "GoldPile_S": ["Scatter for rooms 154 / 176: mix S, M and L, rotate freely about Y, never in a row."],
    "GoldPile_M": ["As GoldPile_S."],
    "GoldPile_L": ["As GoldPile_S; a corner piece."],
    "MarketStall": ["Room 132. DisplayPoint = the clear middle of the counter top, where the shown item goes. "
                    "Counter top 2.1 studs (hip height), awning hem ~3.9 studs."],
    "Astrolabe": ["Room 165 centrepiece. Built at the brief's 4 x 5; scale it 1.5-2x if it must read as the room's "
                  "hero from the balcony (the shapes hold up). SunPoint = the sun's centre (a warm PointLight or a "
                  "slow spin of a separate sun part is a Studio choice)."],
    "GoldenDice_CardFan": ["Room 176 decor: two gold dice and a fan of five gold cards standing in a coin heap. "
                           "Decor only: no suits, no numbers, no stakes; not a gambling machine."],
    "Throne_Sun": ["Room 176, on its own dais (the dais is part of the mesh). SeatPoint = top of the seat cushion "
                   "(a Seat part or a sit animation goes here)."],
    "Torch_Brass": ["Rooms 121 / 154: brass brazier. Put the Fire / ParticleEmitter and a warm PointLight "
                    "(255,190,110, Range 12-16) at FirePoint, the top of the glowing coals."],
}

POINT_WHAT = {
    "FirePoint": "top centre of the coals: the Fire effect and the PointLight go here",
    "SeatPoint": "top of the seat cushion, centred",
    "DisplayPoint": "middle of the counter top, left clear for the displayed item",
    "SunPoint": "centre of the astrolabe's sun",
    "SparklePoint": "just above the lid top: an optional sparkle emitter",
    "BasketPoint": "top of the sand in the hanging bucket",
}


def rb(v):
    """Blender (x, y, z) -> Roblox (x, z, -y)."""
    return [round(v[0], 3) + 0.0, round(v[2], 3) + 0.0, round(-v[1], 3) + 0.0]


def main():
    uvq = json.load(open(os.path.join(KIT, "_qa", "uv.json")))
    rq = json.load(open(os.path.join(KIT, "_qa", "reimport.json")))
    bs = json.load(open(os.path.join(KIT, "_qa", "build_set.json")))
    assets = []
    for n in NAMES:
        r = json.load(open(os.path.join(KIT, n, "build_report.json")))
        lo, hi = r["bbox_min_blender"], r["bbox_max_blender"]
        ctr = [(a + b) / 2 for a, b in zip(lo, hi)]
        e = dict(
            name=n,
            what=r.get("what", ""),
            look=r.get("notes", ""),
            pivot=r["pivot"],
            model_origin=ORIGIN,
            triangles=r["tris"],
            budget=r["budget"],
            under_budget=r["tris"] <= r["budget"],
            size_studs=[abs(x) for x in rb([hi[i] - lo[i] for i in range(3)])],
            brief_size_studs=[abs(x) for x in rb(r["target_dims_blender_xyz"])],
            bbox_centre_from_origin=rb(ctr),
            pivot_offset_from_bbox_centre=rb([-c for c in ctr]),
            files=dict(fbx=f"{n}/{n}.fbx", obj=f"{n}/{n}.obj", mtl=f"{n}/{n}.mtl", glb=f"{n}/{n}.glb"),
            mesh_id="rbxassetid://REPLACE_ME",
            texture="atlas/HelionRooms_atlas_studio.png",
            texture_id="rbxassetid://REPLACE_ME",
            texture_size=1024,
            texel_density_px_per_stud=r["texel_density_px_per_stud"],
            uv_coverage_of_atlas=uvq[n]["coverage"],
            uv_self_overlap_px=uvq[n]["self_overlap_px"],
            uv_range=[uvq[n]["uv_min"], uvq[n]["uv_max"]],
            materials=1,
            render=f"renders/{n}.png",
            collision=COLLISION.get(n, DECOR),
            notes=NOTES.get(n, []),
            reimport_check={fmt: dict(tris=v.get("tris"), dims_blender_xyz=v.get("dims_xyz_blender"),
                                      pivot_ok=v.get("pivot_ok"), uv_overlap_faces=v.get("uv_overlap_faces"),
                                      uv_range=v.get("uv_range"),
                                      images=[i["name"] for i in v.get("images", [])])
                            for fmt, v in rq[n].items()},
        )
        pts = {}
        for k, p in r.get("points_blender", {}).items():
            pts[k] = dict(from_origin=rb(p), from_bbox_centre=rb([p[i] - ctr[i] for i in range(3)]),
                          what=POINT_WHAT.get(k, ""),
                          how="an Attachment named %s: MeshPart-local position = from_bbox_centre" % k)
        if pts:
            e["attachments"] = pts
        assets.append(e)
    man = dict(
        kit="Helion Sands - room dressing props (zone 2, rooms 99 / 121 / 132 / 154 / 165 / 176)",
        units="studs (1 Blender unit = 1 stud)",
        axes="sizes and offsets in Roblox axes (X, Y up, Z). Blender (x, y, z) = Roblox (x, z, -y); the prop's "
             "front (Blender +Y) faces Roblox -Z.",
        import_how=("Import the .fbx (or the .obj) as a MeshPart, set MeshPart.Size to size_studs (the "
                    "importer's FBX unit handling was not tested in Studio; the .obj is unitless studs), set "
                    "PivotOffset = CFrame.new(pivot_offset_from_bbox_centre). Texture: MeshPart.TextureID (or "
                    "SurfaceAppearance.ColorMap) = the ONE shared atlas, Material SmoothPlastic, Color white. "
                    "Base colour only: the painted map carries the edge highlights, darker folds and AO. Attachments: "
                    "add one Attachment per entry of 'attachments' at from_bbox_centre."),
        atlas=dict(
            studio="atlas/HelionRooms_atlas_studio.png",
            raw="atlas/HelionRooms_atlas.png",
            grade_classes="atlas/HelionRooms_gradeclass.png",
            size=[1024, 1024],
            texture_id="rbxassetid://REPLACE_ME",
            set_coverage=uvq["_set"]["coverage"],
            cross_prop_overlap_px=uvq["_set"]["cross_prop_overlap_px"],
            build_coverage=bs.get("atlas_coverage"),
            note=("ONE image for all 12 props (one upload). The _studio file is the one for Roblox: pre-graded per "
                  "material class with the zone 1 place grade (wood L x0.75 C x0.46, gold/brass/clay L x0.88 "
                  "C x0.70, lapis/teal/gems as painted) plus a NEW sand class (sandstone, canvas: L x0.82 C x0.72) "
                  "that is a GUESS until the zone 2 place grade is measured. The raw file is what the Blender "
                  "renders use. Re-grade after editing the raw atlas: python _src/studio_grade.py. Texel density "
                  "~23 px/stud for most props, ~27 on the chests, ~37 on the dice and cards, ~42 on the coin heaps "
                  "(uv_scale), ~17 on the scaffold."),
        ),
        uploads="nothing uploaded; every id is rbxassetid://REPLACE_ME until the user approves the uploads in chat",
        assets=assets,
    )
    path = os.path.join(KIT, "manifest.json")
    with open(path, "w") as f:
        json.dump(man, f, indent=2)
    print("MANIFEST", path, len(assets), "assets")
    for a in assets:
        print(" ", a["name"], a["triangles"], "/", a["budget"], a["size_studs"],
              {k: v["from_origin"] for k, v in a.get("attachments", {}).items()})


main()
