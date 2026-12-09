"""Write assets/models/quais_decor/manifest.json from the build reports
(<Name>/build_report.json), the UV QA (_qa/uv.json) and the re-import QA
(_qa/reimport.json). Plain CPython, no Blender.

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
NAMES = ["Banner_Wall", "WallLantern", "HangingLantern", "CeilingBeam", "BeamBracket", "FishingNet_Wall",
         "ShipWheel_Wall", "OarsCrossed", "BarnacleCluster_A", "BarnacleCluster_B", "BarnacleCluster_C",
         "SeaweedTuft", "CoralClump", "ShellCluster"]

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
    "Banner_Wall": ["One story group per bay (decor-direction section 4): centre it between two pilasters.",
                    "Width 3.44 includes the rod's brass finials; the cloth itself is 2.6 wide.",
                    "No text: the emblem is our own anchor, turquoise with a cream outline."],
    "WallLantern": ["Rule 41: lamps on both sides of a bay, same light. The glass is painted, not emissive: "
                    "put a warm PointLight (e.g. 255,190,110, Range 12-16, Brightness ~1) at LightPoint (an Attachment named LightPoint). "
                    "A small Neon part inside the glass is optional and is a Studio choice."],
    "HangingLantern": ["2 to 4 per room over the play zone. Same light note as WallLantern."],
    "CeilingBeam": ["Lay beams end to end along Roblox X every 8 studs (flush square ends; the ends are painted "
                    "darker so tiled beams read as separate timbers). Straps sit 2 studs from each end, so the "
                    "strap rhythm stays 4 studs when tiled.",
                    "Where a beam meets a wall, rest its end on a BeamBracket (see beam_seat)."],
    "BeamBracket": ["Wall prop under a beam end. The beam's 1.2-stud body drops between the two tabs; its "
                    "underside sits on beam_seat. The beam's origin (top centre) is 1.2 studs above beam_seat, "
                    "and the beam end should overlap the seat by about 1.5 studs."],
    "FishingNet_Wall": ["Hung on the two pegs (pegs give their wall points). Single-sided strands: the net is "
                        "meant to hang flat on a wall, not in open space.",
                        "Four cork floats on the top rope, one turquoise glass float tied at the bottom."],
    "ShipWheel_Wall": ["Bay centrepiece (one story group per bay)."],
    "OarsCrossed": ["Bay centrepiece; the brass peg pins the oars where they cross."],
    "BarnacleCluster_A": ["Wall scatter, the role the reference's wall mushrooms play: clumps near the base "
                          "course, in seams and corners (decor-direction), never one alone. Rotate it in the "
                          "wall plane (about its Roblox Z) and mix A, B and C so clumps do not repeat.",
                          "Tight round clump."],
    "BarnacleCluster_B": ["As A. A diagonal run, small to big to small: lay it along a seam or a corner."],
    "BarnacleCluster_C": ["As A. Two big barnacles ringed by small ones."],
    "SeaweedTuft": ["Wall scatter near the base course and corners; can be scaled 0.8-1.2 and mirrored."],
    "CoralClump": ["Floor scatter in a corner or at a wall foot. Footprint 2.5 x 1.75."],
    "ShellCluster": ["Floor scatter at a wall foot. About 1 stud, as the brief asks: it is a close-range "
                     "detail. Scale it 1.25-1.5 if it is lost at the gameplay camera."],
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
            texture="atlas/QuaisDecor_atlas_studio.png",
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
        if "beam_seat_blender" in r:
            s = r["beam_seat_blender"]
            e["beam_seat"] = dict(from_origin=rb(s), from_bbox_centre=rb([s[i] - ctr[i] for i in range(3)]),
                                  what="top of the seat, centred between the tabs: the beam's underside goes here")
        if "pegs_blender" in r:
            e["pegs"] = dict(from_origin=[rb(p) for p in r["pegs_blender"]],
                             what="where each peg meets the wall (two pegs, 5.5 studs apart)")
        assets.append(e)
    man = dict(
        kit="Les Quais - decor props (zone 1 decor pass, 2026-12-03)",
        units="studs (1 Blender unit = 1 stud)",
        axes="sizes and offsets in Roblox axes (X, Y up, Z). Blender (x, y, z) = Roblox (x, z, -y); the prop's "
             "front (Blender +Y) faces Roblox -Z.",
        import_how=("Import the .fbx (or the .obj) as a MeshPart, set MeshPart.Size to size_studs (the "
                    "importer's FBX unit handling was not tested in Studio; the .obj is unitless studs), set "
                    "PivotOffset = CFrame.new(pivot_offset_from_bbox_centre). Texture: MeshPart.TextureID (or "
                    "SurfaceAppearance.ColorMap) = the ONE shared atlas, Material SmoothPlastic, Color white. "
                    "Base colour only: the painted map carries the edge highlights, darker folds and AO."),
        atlas=dict(
            studio="atlas/QuaisDecor_atlas_studio.png",
            raw="atlas/QuaisDecor_atlas.png",
            grade_classes="atlas/QuaisDecor_gradeclass.png",
            size=[1024, 1024],
            texture_id="rbxassetid://REPLACE_ME",
            set_coverage=uvq["_set"]["coverage"],
            cross_prop_overlap_px=uvq["_set"]["cross_prop_overlap_px"],
            build_coverage=bs.get("atlas_coverage"),
            note=("ONE image for all 14 props (one upload). The _studio file is the one for Roblox: it is "
                  "pre-graded for the place (rule 49: the place adds saturation +0.2, contrast +0.08 and a warm "
                  "tint) per material class: wood/rope/cork L x0.75 C x0.46 (the measured quais_props grade), "
                  "brass/glass/coral L x0.88 C x0.70, shells/barnacles L x0.95 C x0.80, indigo, turquoise, iron, "
                  "stone and seaweed as painted. The raw file is what the Blender renders use. To re-grade "
                  "after editing the raw atlas: python _src/studio_grade.py."),
        ),
        combined_file=dict(
            file="BarnacleCluster_ABC/BarnacleCluster_ABC.fbx",
            what="the three barnacle clumps in one FBX (three meshes, offset -2.5 / 0 / +2.5 studs along X), "
                 "for a single import; each clump also has its own folder",
            tris=rq.get("BarnacleCluster_ABC", {}).get("tris"),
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
