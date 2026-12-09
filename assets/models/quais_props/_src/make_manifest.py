"""Write assets/models/quais_props/manifest.json from the build reports, the
exported .obj files (bbox in Roblox axes) and the re-import QA.

    python make_manifest.py
Roblox axes: the .obj is exported forward -Z / up Y, so its coordinates are
already Roblox's (X, Y up, Z); Blender (x, y, z) -> Roblox (x, z, -y).
"""
import json, os

KIT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAMES = ["Crate_Wood", "Crate_Gold", "CrateStack", "Bollard", "RopeCoil", "Barrel",
         "PierBorderPost", "PierBorderPost_End", "LampPost"]

ROLE = {
    "Crate_Wood": "pickup crate; spawns inside the roped pier zone",
    "Crate_Gold": "rare pickup crate; same footprint as Crate_Wood",
    "CrateStack": "dressing at the pier edge (not a pickup): 4 crates, no stencils, rope-lashed",
    "Bollard": "dressing at the pier edge, next to a rope coil or post",
    "RopeCoil": "dressing on the deck by a bollard or a border post",
    "Barrel": "dressing next to the crate stack",
    "PierBorderPost": "zone border: post + rope span to the next post",
    "PierBorderPost_End": "zone border: last post of a run (no outgoing rope), e.g. both sides of the entrance gap",
    "LampPost": "warm harbour lamp, one row on each side of the zone (rule 41)",
}

NOTES = {
    "Crate_Wood": ["Planks with gaps, dark frame, diagonal braces, indigo iron corner caps with painted bolts, "
                   "turquoise anchor stencil (cream outline) on the lid. No text.",
                   "Symmetric: any yaw works; the lid is the read from the gameplay camera."],
    "Crate_Gold": ["Same geometry as Crate_Wood plus a raised faceted turquoise gem in a cream star on the lid.",
                   "Rich gold planks with a painted sheen, amber frame, polished-gold caps with turquoise bolts, "
                   "painted sparkles.",
                   "Suggested in Studio (controller's choice): a Sparkles/ParticleEmitter or a soft PointLight "
                   "to push the rare read further."],
    "CrateStack": ["Two crates on the deck, one on top (turned 13 deg), a small 2-stud crate in front; "
                   "a taut rope lashing round the two bottom crates.",
                   "Finished on every visible side (only the faces where crates touch are plain frame), so it "
                   "can stand free or against the pier edge.",
                   "Texel density is lower than the pickup crate on purpose (dressing, 4 crates on one 512 map)."],
    "Bollard": ["Indigo cast-iron mushroom bollard, turquoise band, rope loop round the neck with a tail "
                "running to the deck (turquoise whipping at its end)."],
    "RopeCoil": ["One continuous rope: a 2-turn stack and a flat inner spiral, free end with turquoise whipping."],
    "Barrel": ["16 staves, 4 indigo iron hoops, plank lid with a wooden bung."],
    "PierBorderPost": ["Rope span runs along +X (Roblox +X) from this post to the next one 8 studs away; the "
                       "span ends inside the next post's rope collar, so place posts exactly 8 studs apart "
                       "and end every run with a PierBorderPost_End (or another post).",
                       "Rotate the post about Y to turn the rope run (yaw 90 = rope toward Roblox -Z).",
                       "The bbox is not centred on the post: use pivot_offset_to_base so the pivot sits at "
                       "the post's base centre."],
    "PierBorderPost_End": ["Same post, same rope collar, no span."],
    "LampPost": ["Limestone plinth, indigo pole, turquoise collars, lantern with painted warm glass.",
                 "The glass is painted, not emissive: put a PointLight (warm, e.g. 255,190,110) at "
                 "light_spot_roblox_from_centre (MeshPart-local); optionally a small Neon part inside the lantern."],
}

COLLISION = {
    "Crate_Wood": "Box", "Crate_Gold": "Box", "CrateStack": "Hull", "Bollard": "Hull", "RopeCoil": "Box (or CanCollide off)",
    "Barrel": "Hull", "PierBorderPost": "Box on the post only: CanCollide off on the mesh + an invisible "
    "collider part, or Hull", "PierBorderPost_End": "Box", "LampPost": "Hull",
}


def obj_bbox(path):
    lo = [1e9] * 3
    hi = [-1e9] * 3
    with open(path) as f:
        for line in f:
            if line.startswith("v "):
                v = [float(t) for t in line.split()[1:4]]
                for i in range(3):
                    lo[i] = min(lo[i], v[i])
                    hi[i] = max(hi[i], v[i])
    return lo, hi


def r3(v):
    return [round(x, 3) for x in v]


def main():
    qa_path = os.path.join(KIT, "_qa", "reimport.json")
    qa = json.load(open(qa_path)) if os.path.exists(qa_path) else {}
    out = {
        "kit": "Les Quais - Crate Pier props",
        "units": "studs (1 Blender unit = 1 stud)",
        "axes": "sizes and offsets in Roblox axes (X, Y up, Z). Blender +Y (the model's front) = Roblox -Z.",
        "import": ("Import the .fbx (or .obj) as a MeshPart, then set MeshPart.Size to size_studs: the "
                   "importer's FBX unit handling was not tested in Studio, the .obj is unitless studs. "
                   "Texture: MeshPart.TextureID (or SurfaceAppearance.ColorMap) = the PNG; Material "
                   "SmoothPlastic, Color white. Base colour only: the painted map already carries edge "
                   "highlights and darker folds."),
        "uploads": "nothing uploaded; uploads need the user's OK",
        "assets": [],
    }
    for n in NAMES:
        rep = json.load(open(os.path.join(KIT, n, "build_report.json")))
        lo, hi = obj_bbox(os.path.join(KIT, n, n + ".obj"))
        size = [hi[i] - lo[i] for i in range(3)]
        ctr = [(hi[i] + lo[i]) / 2 for i in range(3)]
        a = {
            "name": n,
            "role": ROLE[n],
            "triangles": rep["tris"],
            "budget": rep["budget"],
            "size_studs": r3(size),
            "files": {
                "fbx": f"{n}/{n}.fbx", "obj": f"{n}/{n}.obj", "mtl": f"{n}/{n}.mtl", "glb": f"{n}/{n}.glb",
            },
            "texture": rep["texture"],
            "texture_size": rep["texture_size"],
            "texel_density_px_per_stud": rep["texel_density_px_per_stud"],
            "uv_coverage": rep["uv_coverage"],
            "render": rep["render"],
            "materials": rep["materials"],
            "model_origin": "base centre on the ground (Blender origin); front = Roblox -Z",
            "bbox_centre_from_origin": r3(ctr),
            "collision_fidelity_hint": COLLISION[n],
            "notes": NOTES[n],
        }
        # pivot_offset_to_base: from the MeshPart's centre (bbox centre) to the model origin
        a["pivot_offset_to_base"] = r3([-ctr[0], -ctr[1], -ctr[2]])
        if n == "LampPost":
            lb = rep.get("light_spot_blender", [0, 0, 8.53])
            spot = [lb[0], lb[2], -lb[1]]
            a["light_spot_roblox_from_base"] = r3(spot)
            a["light_spot_roblox_from_centre"] = r3([spot[i] - ctr[i] for i in range(3)])
        if n == "PierBorderPost":
            a["rope_span_studs"] = 8.0
            a["next_post_offset_from_base"] = [8.0, 0.0, 0.0]
        if n == "Crate_Gold":
            a["shares_geometry_with"] = "Crate_Wood (plus the lid gem)"
        if n in qa:
            a["reimport_check"] = {fmt: dict(tris=v.get("tris"), dims_blender_xyz=v.get("dims_xyz_blender"),
                                             uv_overlap_faces=v.get("uv_overlap_faces"),
                                             texture_bound=bool(v.get("images")))
                                   for fmt, v in qa[n].items()}
        out["assets"].append(a)
    with open(os.path.join(KIT, "manifest.json"), "w") as f:
        json.dump(out, f, indent=2)
    for a in out["assets"]:
        print(a["name"], a["triangles"], a["size_studs"], a["texture_size"], a["bbox_centre_from_origin"])


main()
