"""QA for the SHARED atlas (adapted from quais_decor/_src/qa_uv.py, multi-mesh groups):
read the UVs back from every EXPORTED .obj, draw each mesh's wire on the studio atlas in its
own colour, and measure per-mesh coverage, self overlap and overlap with every other mesh
of the kit (none may share texels: the glyphs and rays are recoloured on their own).

    python -I qa_uv.py                 -> _qa/atlas_uv.png + _qa/uv.json
Plain CPython (numpy + Pillow).
"""
import os, json, colorsys
import numpy as np
from PIL import Image, ImageDraw

KIT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ATLAS = os.path.join(KIT, "atlas", "HelionPlay_atlas_studio.png")
GROUPS = ["Incubator", "Incubator_Cover", "FloorPlate_Red", "SandTornado", "UpgradeBoard_Sun"]
# SunStele and SunRays_Wall were dropped with room 121 (see _unused/)


def read_obj(path):
    """{object name: (vt array, faces as vt index lists)}; vt indices are global in OBJ."""
    vt, objs, cur = [], {}, None
    for line in open(path):
        if line.startswith("o "):
            cur = line.split(None, 1)[1].strip()
            objs[cur] = []
        elif line.startswith("vt "):
            vt.append([float(x) for x in line.split()[1:3]])
        elif line.startswith("f "):
            objs.setdefault(cur, []).append([int(t.split("/")[1]) - 1 for t in line.split()[1:]])
    vt = np.array(vt)
    return {n: (vt, fs) for n, fs in objs.items()}


def raster(cnt, a, b, c):
    """+1 on every texel whose CENTRE lies strictly inside triangle abc (pixel coords)."""
    H, W = cnt.shape
    x0, x1 = int(max(0, np.floor(min(a[0], b[0], c[0])))), int(min(W, np.ceil(max(a[0], b[0], c[0]))))
    y0, y1 = int(max(0, np.floor(min(a[1], b[1], c[1])))), int(min(H, np.ceil(max(a[1], b[1], c[1]))))
    if x1 <= x0 or y1 <= y0:
        return
    X, Y = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)

    def edge(p, q):
        return (q[0] - p[0]) * (Y - p[1]) - (q[1] - p[1]) * (X - p[0])
    area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    if abs(area) < 1e-12:
        return
    s = 1.0 if area > 0 else -1.0
    inside = (edge(b, c) * s > 1e-9) & (edge(c, a) * s > 1e-9) & (edge(a, b) * s > 1e-9)
    cnt[y0:y1, x0:x1] += inside


def main():
    tex = Image.open(ATLAS).convert("RGB")
    W, H = tex.size
    im = tex.copy()
    d = ImageDraw.Draw(im)
    owner = np.zeros((H, W), np.int32)
    res = {}
    allm = [(g, n, v) for g in GROUPS for n, v in read_obj(os.path.join(KIT, g, g + ".obj")).items()]
    for k, (g, n, (vt, faces)) in enumerate(allm):
        r, gg, b = colorsys.hsv_to_rgb(k / len(allm), 0.9, 1.0)
        colr = (int(r * 255), int(gg * 255), int(b * 255))
        cnt = np.zeros((H, W), np.int32)
        used = sorted({i for f in faces for i in f})
        for f in faces:
            pts = [(vt[i][0] * W, (1 - vt[i][1]) * H) for i in f]
            d.line(pts + [pts[0]], fill=colr, width=1)
            for j in range(1, len(pts) - 1):
                raster(cnt, pts[0], pts[j], pts[j + 1])
        cov = cnt > 0
        u = vt[used]
        res[n] = dict(group=g, tris=len(faces), coverage=round(float(cov.mean()), 5),
                      self_overlap_px=int((cnt > 1).sum()), uv_min=u.min(0).round(4).tolist(),
                      uv_max=u.max(0).round(4).tolist())
        owner += cov.astype(np.int32)
        print("QA_UV", n, json.dumps(res[n]))
    res["_set"] = dict(meshes=len(allm), coverage=round(float((owner > 0).mean()), 4),
                       cross_mesh_overlap_px=int((owner > 1).sum()), atlas=os.path.basename(ATLAS), size=[W, H])
    print("QA_UV_SET", json.dumps(res["_set"]))
    os.makedirs(os.path.join(KIT, "_qa"), exist_ok=True)
    im.save(os.path.join(KIT, "_qa", "atlas_uv.png"))
    with open(os.path.join(KIT, "_qa", "uv.json"), "w") as f:
        json.dump(res, f, indent=2)


main()
