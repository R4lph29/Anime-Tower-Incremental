import sys, types, numpy as np
for m in ("bpy", "bmesh", "gam"):
    sys.modules[m] = types.ModuleType(m)
mu = types.ModuleType("mathutils"); mu.Vector = mu.Matrix = object; sys.modules["mathutils"] = mu
import quais_lib as Q
from PIL import Image
N = 256
ys, xs = np.mgrid[0:N, 0:N]
x = (xs / N - 0.5) * 1.6; y = -(ys / N - 0.5) * 1.6
x, y = x.ravel(), y.ravel()
tiles = []
for kind in ("anchor", "star", "gem", "bolt", "glint"):
    a, c = Q.STAMPS[kind](x, y, dict(), None)
    col = Q.lin("#C17F45") * (1 - a[:, None]) + c * a[:, None]
    tiles.append((Q.l2s(col).reshape(N, N, 3) * 255).astype(np.uint8))
Image.fromarray(np.concatenate(tiles, 1)).save(sys.argv[1])
