"""QA (uv-guided-texturing, verify step 1) for the SHARED atlas: read the UVs back
from every EXPORTED .obj, draw each prop's wire on the atlas in its own colour, and
measure per-prop coverage, self overlap and overlap with the other props.

    python qa_uv.py                 -> _qa/atlas_uv.png + _qa/uv.json
Plain CPython (numpy + Pillow).
"""
import os, json, colorsys
import numpy as np
from PIL import Image, ImageDraw

KIT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ATLAS = os.path.join(KIT, "atlas", "HelionRooms_atlas_studio.png")
NAMES = ["Chest_Sand", "Chest_Tomb", "Sarcophagus", "Scaffold_Wood", "GoldPile_S", "GoldPile_M", "GoldPile_L",
         "MarketStall", "Astrolabe", "GoldenDice_CardFan", "Throne_Sun", "Torch_Brass"]


def read_obj(path):
    vt, faces = [], []
    for line in open(path):
        if line.startswith("vt "):
            vt.append([float(x) for x in line.split()[1:3]])
        elif line.startswith("f "):
            faces.append([int(t.split("/")[1]) - 1 for t in line.split()[1:]])
    return np.array(vt), faces


def raster(cnt, a, b, c):
    """Add 1 to every texel whose CENTRE lies strictly inside triangle abc (pixel coords).
    Centre sampling, so two triangles that only share an edge never count as overlap
    (a filled-polygon raster counts the shared edge pixels twice)."""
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
    e0, e1, e2 = edge(b, c) * s, edge(c, a) * s, edge(a, b) * s
    inside = (e0 > 1e-9) & (e1 > 1e-9) & (e2 > 1e-9)
    cnt[y0:y1, x0:x1] += inside


def main():
    tex = Image.open(ATLAS).convert("RGB")
    W, H = tex.size
    im = tex.copy()
    d = ImageDraw.Draw(im)
    owner = np.zeros((H, W), np.int32)          # how many props cover each pixel
    res = {}
    for k, n in enumerate(NAMES):
        vt, faces = read_obj(os.path.join(KIT, n, n + ".obj"))
        r, g, b = colorsys.hsv_to_rgb(k / len(NAMES), 0.9, 1.0)
        colr = (int(r * 255), int(g * 255), int(b * 255))
        cnt = np.zeros((H, W), np.int32)
        for f in faces:
            pts = [(vt[i][0] * W, (1 - vt[i][1]) * H) for i in f]
            d.line(pts + [pts[0]], fill=colr, width=1)
            for j in range(1, len(pts) - 1):              # fan, in case a face is not a triangle
                raster(cnt, pts[0], pts[j], pts[j + 1])
        cov = cnt > 0
        res[n] = dict(tris=len(faces), coverage=round(float(cov.mean()), 4), self_overlap_px=int((cnt > 1).sum()),
                      uv_min=vt.min(0).round(4).tolist(), uv_max=vt.max(0).round(4).tolist())
        owner += cov.astype(np.int32)
        print("QA_UV", n, json.dumps(res[n]))
    res["_set"] = dict(coverage=round(float((owner > 0).mean()), 4), cross_prop_overlap_px=int((owner > 1).sum()),
                       atlas=os.path.basename(ATLAS), size=[W, H])
    print("QA_UV_SET", json.dumps(res["_set"]))
    os.makedirs(os.path.join(KIT, "_qa"), exist_ok=True)
    im.save(os.path.join(KIT, "_qa", "atlas_uv.png"))
    Image.fromarray(((owner > 0) * 255).astype(np.uint8)).save(os.path.join(KIT, "_qa", "atlas_mask.png"))
    with open(os.path.join(KIT, "_qa", "uv.json"), "w") as f:
        json.dump(res, f, indent=2)


main()
