"""QA (uv-guided-texturing, verify step 1): overlay the UV wire read back from the
EXPORTED .obj on the painted atlas, and measure coverage/overlap from the file.
    python qa_uv.py Crate_Wood [out.png]"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw

KIT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
name = sys.argv[1]
out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(KIT, "_qa", name + "_uv.png")
vt, faces = [], []
for line in open(os.path.join(KIT, name, name + ".obj")):
    if line.startswith("vt "):
        vt.append([float(x) for x in line.split()[1:3]])
    elif line.startswith("f "):
        faces.append([int(t.split("/")[1]) - 1 for t in line.split()[1:]])
vt = np.array(vt)
tex = Image.open(os.path.join(KIT, name, name + "_tex.png")).convert("RGB")
W, H = tex.size
im = tex.copy()
d = ImageDraw.Draw(im)
cnt = np.zeros((H, W), np.int32)
for f in faces:
    pts = [(vt[i][0] * W, (1 - vt[i][1]) * H) for i in f]
    d.line(pts + [pts[0]], fill=(255, 0, 140), width=1)
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).polygon(pts, fill=1)
    cnt += np.asarray(m, np.int32)
os.makedirs(os.path.dirname(out), exist_ok=True)
im.save(out)
print(name, "tris", len(faces), "coverage %.3f" % (cnt > 0).mean(), "overlap_px", int((cnt > 1).sum()),
      "uv range", vt.min(0).round(3).tolist(), vt.max(0).round(3).tolist())
