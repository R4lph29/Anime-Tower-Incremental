"""Write assets/models/helion_decor/manifest.json from the build reports
(<Name>/build_report.json), the UV QA (_qa/uv.json) and the re-import QA
(_qa/reimport.json). Plain CPython, no Blender.
Copied from quais_decor/_src/make_manifest.py, notes rewritten for the Helion kit.

    python make_manifest.py

Axes: Blender (x, y, z) -> Roblox (x, z, -y). Blender +Y is the prop's front
(out of the wall), so a wall prop's front faces Roblox -Z. Every offset below is
in Roblox axes and studs.

Pivots (the brief): wall props -> origin at the back centre, back face on the
wall plane, front toward -Z; ceiling props -> origin at the top centre; floor
props -> origin at the bottom centre. A MeshPart imported in Studio is centred on
its bounding box, so each entry gives pivot_offset_from_bbox_centre: set
MeshPart.PivotOffset = CFrame.new(that vector) and the part's pivot lands on the
designed origin (back of a wall prop on the wall, top of a ceiling prop on the
ceiling, bottom of a floor prop on the floor).
"""
import json, os

KIT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAMES = ["Column_Papyrus", "Column_Papyrus_Short", "Banner_SunDisk", "WallLantern_Brass", "HangingLantern_Brass",
         "Jar_Clay_A", "Jar_Clay_B", "Jar_Clay_C", "CatStatue", "ScarabRelief", "WingedSunDisk", "WallNiche",
         "SandDrift", "SandTrickle", "Cactus_Small"]

ORIGIN = {
    "wall": "back centre: the back face lies on the wall plane, the prop's front faces Roblox -Z",
    "ceiling": "top centre: the top face lies on the ceiling plane, the prop hangs toward Roblox -Y",
    "floor": "bottom centre: the base lies on the floor, the prop's front faces Roblox -Z",
}

COLLISION = {
    # decor: nothing here should block, be touched or be hit by raycasts
    "default": dict(CanCollide=False, CanTouch=False, CanQuery=False, CollisionFidelity="Box",
                    RenderFidelity="Automatic", CastShadow=True),
}

NOTES = {
    "Column_Papyrus": ["Free-standing papyrus column: colonnades, both sides of a doorway (design section 3). "
                       "Solid decor: if players can walk into it, give it an invisible Anchored Part (cylinder "
                       "about 1.6 wide) as the blocker; the MeshPart itself stays non-colliding.",
                       "Width 2.15 is the plinth and the capital flare; the shaft is about 1.5."],
    "Column_Papyrus_Short": ["The same column, shaft 4 studs shorter (8 tall): low rooms, half levels, "
                             "beside a door frame. Same blocker note as Column_Papyrus."],
    "Banner_SunDisk": ["One story group per bay (decor-direction section 4): centre it between two pilasters, "
                       "a WingedSunDisk above it and a WallLantern_Brass each side work as one group.",
                       "Width 3.84 includes the rod's gold finials; the cloth itself is 2.6 wide.",
                       "No text. The emblem is our own winged sun disk."],
    "WallLantern_Brass": ["Rule 41: lamps on both sides of a bay, same light. The glass is painted (warm #FFCF82 family), not emissive: put a warm PointLight (e.g. 255,190,110, Range 12-16, Brightness ~1) at LightPoint (an Attachment named LightPoint). A small Neon part inside the glass is optional and is a Studio choice."],
    "HangingLantern_Brass": ["2 to 4 per room over the play zone. Same light note as WallLantern_Brass."],
    "Jar_Clay_A": ["Scatter in clumps (decor-direction): mix A, B and C at a pilaster foot, in a corner or in a "
                   "WallNiche (on niche_floor). Rotate each one about Roblox Y so the bands do not line up."],
    "Jar_Clay_B": ["As Jar_Clay_A."],
    "Jar_Clay_C": ["As Jar_Clay_A; the small one, fits beside a bigger jar or on a ledge."],
    "CatStatue": ["Made for the WallNiche: set its pivot on the niche's niche_floor point. Also works on a "
                  "plinth by a door or at a landing."],
    "ScarabRelief": ["Wall plaque between banners or above a door; one per wall, it is a focal piece."],
    "WingedSunDisk": ["Over a doorway (on the lintel), over a Banner_SunDisk, or on a board top (design "
                      "section 3). 8 studs wide: it needs a wall at least 9 studs wide."],
    "WallNiche": ["Arched recess frame that sits proud of a wall (1.7 deep): hosts a CatStatue or a jar on "
                  "niche_floor. The inside is painted warm and lit; a weak warm PointLight in it is optional."],
    "SandDrift": ["Floor scatter at a wall foot or in a corner, the high edge flush against the wall (the "
                  "prop's back, Roblox +Z). Can be mirrored and scaled 0.8-1.3."],
    "SandTrickle": ["Wall scatter: a crack in a joint, a ribbon of sand falling from it, grains breaking up, "
                    "a small pile. The bbox bottom is the pile's base: set it on the floor or a ledge. A "
                    "ParticleEmitter of a few sand grains at the crack is an optional Studio touch."],
    "Cactus_Small": ["Floor scatter near corners, landings and wall feet, alone or beside a SandDrift. Keep "
                     "it to one or two per room: it is the one green note."],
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
            role=r.get("notes", ""),
            pivot=r["pivot"],
            model_origin=ORIGIN[r["pivot"]],
            triangles=r["tris"],
            budget=r["budget"],
            under_budget=r["tris"] <= r["budget"],
            size_studs=[abs(x) for x in rb([hi[i] - lo[i] for i in range(3)])],
            brief_size_studs=[abs(x) for x in rb(r["target_dims_blender_xyz"])],
            bbox_centre_from_origin=rb(ctr),
            pivot_offset_from_bbox_centre=rb([-c for c in ctr]),
            files=dict(fbx=f"{n}/{n}.fbx", obj=f"{n}/{n}.obj", mtl=f"{n}/{n}.mtl", glb=f"{n}/{n}.glb"),
            mesh_id="rbxassetid://REPLACE_ME",
            texture="atlas/HelionDecor_atlas_studio.png",
            texture_id="rbxassetid://REPLACE_ME",
            texture_size=1024,
            texel_density_px_per_stud=r["texel_density_px_per_stud"],
            uv_coverage_of_atlas=uvq[n]["coverage"],
            uv_self_overlap_px=uvq[n]["self_overlap_px"],
            uv_range=[uvq[n]["uv_min"], uvq[n]["uv_max"]],
            materials=1,
            render=f"renders/{n}.png",
            collision=COLLISION["default"],
            notes=NOTES.get(n, []),
            reimport_check={fmt: dict(tris=v.get("tris"), dims_blender_xyz=v.get("dims_xyz_blender"),
                                      pivot_ok=v.get("pivot_ok"), uv_overlap_faces=v.get("uv_overlap_faces"),
                                      uv_range=v.get("uv_range"),
                                      images=[i["name"] for i in v.get("images", [])])
                            for fmt, v in rq[n].items()},
        )
        if "light_point_blender" in r:
            lp = r["light_point_blender"]
            e["LightPoint"] = dict(
                name="LightPoint",
                from_origin=rb(lp),
                from_bbox_centre=rb([lp[i] - ctr[i] for i in range(3)]),
                what="centre of the lantern glass: put the PointLight here (MeshPart-local: use from_bbox_centre "
                     "on an Attachment, or from_origin relative to the pivot once PivotOffset is set)")
        if "niche_floor_blender" in r:
            nf = r["niche_floor_blender"]
            e["niche_floor"] = dict(name="niche_floor", from_origin=rb(nf),
                                    from_bbox_centre=rb([nf[i] - ctr[i] for i in range(3)]),
                                    what="centre of the niche's floor (top of the sill inside the arch): put the "
                                         "CatStatue's or a jar's pivot here (an Attachment named niche_floor)")
        for k in ("wall_side", "foot_note"):
            if k in r:
                e[k] = r[k]
        assets.append(e)
    man = dict(
        kit="Helion Sands - wall and tower decor props (zone 2 decor pass, 2026-12-09)",
        units="studs (1 Blender unit = 1 stud)",
        axes="sizes and offsets in Roblox axes (X, Y up, Z). Blender (x, y, z) = Roblox (x, z, -y); the prop's "
             "front (Blender +Y) faces Roblox -Z.",
        import_how=("Import the .fbx (or the .obj) as a MeshPart, set MeshPart.Size to size_studs (the "
                    "importer's FBX unit handling was not tested in Studio; the .obj is unitless studs), set "
                    "PivotOffset = CFrame.new(pivot_offset_from_bbox_centre). Texture: MeshPart.TextureID (or "
                    "SurfaceAppearance.ColorMap) = the ONE shared atlas, Material SmoothPlastic, Color white. "
                    "Base colour only: the painted map carries the edge highlights, darker folds and AO."),
        atlas=dict(
            studio="atlas/HelionDecor_atlas_studio.png",
            raw="atlas/HelionDecor_atlas.png",
            grade_classes="atlas/HelionDecor_gradeclass.png",
            size=[1024, 1024],
            texture_id="rbxassetid://REPLACE_ME",
            set_coverage=uvq["_set"]["coverage"],
            cross_prop_overlap_px=uvq["_set"]["cross_prop_overlap_px"],
            build_coverage=bs.get("atlas_coverage"),
            note=("ONE image for all 15 props (one upload). The _studio file is the one for Roblox: it is "
                  "pre-graded for the place (rule 49) per material class: clay L x0.82 C x0.62, gold/brass/glass "
                  "L x0.88 C x0.70, sandstone and sand L x0.95 C x0.80, lapis, teal gem, cactus and flower as "
                  "painted. These factors are the zone 1 measures carried over: the zone 2 place grade is NOT "
                  "measured yet, check a jar and a column in Studio before the upload. The raw file is what "
                  "the Blender renders use. To re-grade after editing the raw atlas: python _src/studio_grade.py."),
        ),
        uploads="nothing uploaded; every id is rbxassetid://REPLACE_ME until the user approves the uploads in chat",
        assets=assets,
    )
    path = os.path.join(KIT, "manifest.json")
    with open(path, "w") as f:
        json.dump(man, f, indent=2)
    print("MANIFEST", path, len(assets), "assets")
    for a in assets:
        print(" ", a["name"], a["pivot"], a["triangles"], "/", a["budget"], a["size_studs"],
              a.get("LightPoint", {}).get("from_origin", ""))


main()
