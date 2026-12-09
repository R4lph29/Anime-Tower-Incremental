"""Write assets/models/helion_play/manifest.json from the build reports
(<Group>/build_report.json), the UV QA (_qa/uv.json) and the re-import QA
(_qa/reimport.json). Plain CPython, no Blender.

    python -I make_manifest.py

Axes: Blender (x, y, z) -> Roblox (x, z, -y). Blender +Y is the prop's front, so
the front faces Roblox -Z. Every size and offset below is in Roblox axes, in studs.

Each group is ONE file holding its named meshes (Incubator + Incubator_Glass; the
others one mesh each). A MeshPart imported in Studio is centred on its own bounding
box, so every mesh entry gives:
  offset_from_origin           where the mesh's bbox centre sits from the group's
                               designed origin (place the MeshPart's CFrame there)
  pivot_offset_from_bbox_centre set MeshPart.PivotOffset = CFrame.new(this) and
                               the part's pivot lands on the group origin
"""
import json, os

KIT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GROUPS = ["Incubator", "Incubator_Cover", "FloorPlate_Red", "SandTornado", "UpgradeBoard_Sun"]

ORIGIN = {
    "floor": "bottom centre: the base lies on the floor, the front faces Roblox -Z",
    "wall": "back centre: the back face lies on the wall plane (centred in width and height), the front faces "
            "Roblox -Z",
    "axis": "on the spin axis at the foot: X = Z = 0 is the axis the funnel turns about, Y = 0 is its base",
}

COLLISION = {
    "Incubator": dict(
        Incubator=dict(CanCollide=True, CanTouch=False, CanQuery=True, CollisionFidelity="Box",
                       note="a 5 x 8 x 5 box is the machine's footprint; players walk round it"),
        Incubator_Glass=dict(CanCollide=False, CanTouch=False, CanQuery=False, CollisionFidelity="Box",
                             Transparency=0.65, Material="Glass or SmoothPlastic",
                             note="the body's box already blocks; the glass is painted pale with two thin "
                                  "highlights, Transparency 0.6-0.7 keeps the tornado and relic readable")),
    "Incubator_Cover": dict(Incubator_Cover=dict(
        CanCollide=False, CanTouch=False, CanQuery=False, CollisionFidelity="Box",
        note="shown only while the machine is locked; same CFrame as the Incubator (it shares its origin)")),
    "FloorPlate_Red": dict(FloorPlate_Red=dict(
        CanCollide=True, CanTouch=False, CanQuery=False, CollisionFidelity="Box",
        note="0.2 thick, walked onto. Detect the step with a separate invisible, CanCollide=false cylinder "
             "(diameter 5.3, height ~2) centred on StepZone, not with the round mesh's box")),
    "SandTornado": dict(SandTornado=dict(
        CanCollide=False, CanTouch=False, CanQuery=False, CollisionFidelity="Box", Anchored=True,
        note="spin it about its own Y (origin on the axis), e.g. 90-180 deg/s; it clears the glass by 0.07 at "
             "its widest when spun")),
    "UpgradeBoard_Sun": dict(UpgradeBoard_Sun=dict(
        CanCollide=False, CanTouch=False, CanQuery=False, CollisionFidelity="Box",
        note="the wall behind it blocks; the UI goes on the three panels (see panels)")),
}

NOTES = {
    "Incubator": [
        "Room 110: 6 per room, 3 each side of the aisle, each facing the aisle (rotate 90 / -90 about Y).",
        "The glass is its own mesh (Incubator_Glass) so it can be transparent; keep both in one Model.",
        "Inside the glass: a sand bed (top at 2.05) for the tornado, and room for the relic at RelicSpot.",
        "Height 8.01 to the knob; the glass cylinder is 3.94 across and 4.5 tall (1.7 to 6.2).",
    ],
    "Incubator_Cover": [
        "Put it on the SAME CFrame as the Incubator it covers (identical origin): it drapes the cap, the glass "
        "and the posts and stops on the base, leaving the ankh plaque and the base frieze visible.",
        "Locked state: the padlock hangs at the rope knot on the front; show PriceTagSpot's BillboardGui above it.",
        "Remove (or tween away) the cover when the machine is unlocked.",
    ],
    "FloorPlate_Red": [
        "OWNER RULE: it is NOT a button. Flat slab, 0.2 thick, nothing raised: the player walks onto it to "
        "collect the relics and relaunch the incubator.",
        "One per incubator, in front of it (PlateHint on the Incubator is only a suggestion).",
    ],
    "SandTornado": [
        "Lives inside the Incubator glass: its origin goes on the Incubator's TornadoSpot.",
        "Height 3.98 (not 5): that is what fits in the 4.5-stud glass over the sand bed.",
        "The axis bends (S-curve) and the mouth leans 0.4 to one side, so a spin reads as a wobble.",
    ],
    "UpgradeBoard_Sun": [
        "Room 110 back wall, facing the entrance (rule 50). The three dark panels are EMPTY: the upgrade UI goes "
        "on them in Roblox (SurfaceGuis).",
        "Brass frame, teal gems, winged sun disk on top (the wings reach 6.9 above the origin).",
    ],
}


def rb(v):
    """Blender (x, y, z) -> Roblox (x, z, -y)."""
    return [round(v[0], 3) + 0.0, round(v[2], 3) + 0.0, round(-v[1], 3) + 0.0]


def size(v):
    return [abs(x) for x in rb(v)]


def main():
    uvq = json.load(open(os.path.join(KIT, "_qa", "uv.json")))
    rq = json.load(open(os.path.join(KIT, "_qa", "reimport.json")))
    bs = json.load(open(os.path.join(KIT, "_qa", "build_set.json")))
    groups = []
    for g in GROUPS:
        r = json.load(open(os.path.join(KIT, g, "build_report.json")))
        lo, hi = r["bbox_min_blender"], r["bbox_max_blender"]
        ctr = [(a + b) / 2 for a, b in zip(lo, hi)]
        meshes = []
        for m in r["meshes"]:
            mlo, mhi = m["bbox_min_blender"], m["bbox_max_blender"]
            mc = [(a + b) / 2 for a, b in zip(mlo, mhi)]
            e = dict(
                name=m["name"],
                triangles=m["tris"],
                budget=m["budget"],
                under_budget=m["under_budget"],
                size_studs=size(m["dims_blender_xyz"]),
                offset_from_origin=rb(mc),
                pivot_offset_from_bbox_centre=rb([-c for c in mc]),
                mesh_id="rbxassetid://REPLACE_ME",
                texel_density_px_per_stud=m["texel_density_px_per_stud"],
                uv_coverage_of_atlas=uvq[m["name"]]["coverage"],
                uv_self_overlap_px=uvq[m["name"]]["self_overlap_px"],
            )
            meshes.append(e)
        e = dict(
            name=g,
            what=r.get("what", ""),
            style=r.get("style", ""),
            pivot=r["pivot"],
            model_origin=ORIGIN[r["pivot"]],
            triangles=r["tris"],
            budget=r["budget"],
            under_budget=r["tris"] <= r["budget"],
            size_studs=size(r["dims_blender_xyz"]),
            brief_size_studs=size(r["target_dims_blender_xyz"]),
            bbox_centre_from_origin=rb(ctr),
            pivot_offset_from_bbox_centre=rb([-c for c in ctr]),
            files=dict(fbx=f"{g}/{g}.fbx", obj=f"{g}/{g}.obj", mtl=f"{g}/{g}.mtl", glb=f"{g}/{g}.glb"),
            meshes=meshes,
            texture="atlas/HelionPlay_atlas_studio.png",
            texture_id="rbxassetid://REPLACE_ME",
            texture_size=1024,
            materials=1,
            render=f"renders/{g}.png",
            collision=COLLISION[g],
            notes=NOTES.get(g, []),
            reimport_check={fmt: dict(tris=v.get("tris"), tris_match_build=v.get("tris_match_build"),
                                      bbox_matches_build=v.get("bbox_matches_build"), pivot_ok=v.get("pivot_ok"),
                                      meshes=v.get("meshes"), missing=v.get("missing"),
                                      uv_overlap_faces=v.get("uv_overlap_faces_group"),
                                      uv_range=v.get("uv_range"), images=v.get("images"))
                            for fmt, v in rq[g].items() if isinstance(v, dict)},
        )
        if r.get("pivot_ref") and r["pivot_ref"][0] != g:
            e["shares_origin_with"] = r["pivot_ref"][0]
        if "spots_blender" in r:
            e["spots"] = {k: dict(from_origin=rb(v["at"]), what=v["what"]) for k, v in r["spots_blender"].items()}
        if "panels_blender" in r:
            e["panels"] = dict(
                what="the three EMPTY UI panels, left to right as the player faces the board. For each, a thin "
                     "invisible part (Transparency 1, CanCollide false) of size_studs at centre_from_origin, "
                     "with a SurfaceGui on its Front face (-Z), is the easiest host for the upgrade UI.",
                panel_face_depth_studs=0.5,
                list=[dict(index=i + 1, centre_from_origin=rb(p["centre"]),
                           size_studs=[p["size_xz"][0], p["size_xz"][1], 0.05])
                      for i, p in enumerate(r["panels_blender"])],
            )
        groups.append(e)
    man = dict(
        kit="Helion Sands - gameplay props (zone 2, rooms 110 and 121, 2026-12-09)",
        units="studs (1 Blender unit = 1 stud)",
        axes="sizes and offsets in Roblox axes (X, Y up, Z). Blender (x, y, z) = Roblox (x, z, -y); the prop's "
             "front (Blender +Y) faces Roblox -Z.",
        import_how=("Import the group's .fbx (or .obj) with the 3D Importer: each named mesh becomes its own "
                    "MeshPart in one Model at its offset_from_origin (the importer's FBX unit handling was not "
                    "tested in Studio; the .obj is plain studs). Check each MeshPart.Size against size_studs and "
                    "set PivotOffset = CFrame.new(pivot_offset_from_bbox_centre). Texture: MeshPart.TextureID (or "
                    "SurfaceAppearance.ColorMap) = the ONE shared atlas, Material SmoothPlastic, Color white. "
                    "Base colour only: the painted map carries the edge highlights, the darker folds and the AO."),
        atlas=dict(
            studio="atlas/HelionPlay_atlas_studio.png",
            raw="atlas/HelionPlay_atlas.png",
            grade_classes="atlas/HelionPlay_gradeclass.png",
            size=[1024, 1024],
            texture_id="rbxassetid://REPLACE_ME",
            set_coverage=uvq["_set"]["coverage"],
            cross_mesh_overlap_px=uvq["_set"]["cross_mesh_overlap_px"],
            build_seconds=bs.get("seconds"),
            note=("ONE image for all 6 meshes (one upload). The _studio file is the one for Roblox: it is "
                  "pre-graded per material class for the place's colour correction (rule 49): wood/rope class 1, "
                  "brass/red/gold class 2, canvas/glass class 3, sandstone/sand class 4; lapis, gems and the dark "
                  "panels are kept as painted. Class 4 (sand) is a first guess (L x0.84, C x0.62), NOT measured "
                  "in a zone 2 place: if the sandstone looks washed out or too grey in Play, re-grade it. The raw "
                  "file is what the Blender renders use."),
        ),
        uploads="nothing uploaded; every id is rbxassetid://REPLACE_ME until the user approves the uploads in chat",
        unused=dict(
            what="SunStele (+ SunStele_Glyph1..9) and SunRays_Wall (+ SunRay1..9): built, then dropped when the "
                 "owner removed the Sun Stele room (palier 121). NOT part of this kit, NOT in the shared atlas.",
            where="_unused/SunStele/, _unused/SunRays_Wall/ (fbx, obj, glb, build_report), their renders in "
                  "_unused/renders/, their last manifest entries in _unused/manifest_with_stele.json",
            atlas="their UVs only match the OLD atlas copied to _unused/atlas/ (not atlas/); to revive them, "
                  "empty DROPPED in _src/helion_props.py and rebuild, so all groups share one atlas again",
        ),
        groups=groups,
    )
    path = os.path.join(KIT, "manifest.json")
    with open(path, "w") as f:
        json.dump(man, f, indent=2)
    print("MANIFEST", path, len(groups), "groups", sum(len(g["meshes"]) for g in groups), "meshes")
    for g in groups:
        print(" ", g["name"], g["pivot"], g["triangles"], "/", g["budget"], g["size_studs"])


main()
