"""glyphs.py -- the nine Sun Stele glyphs (and the incubator's ankh) as 2D signed
distance fields, turned into clean outline polygons for extrusion.

Pure numpy, so it runs in Blender and in plain CPython (python -I glyphs.py writes
_qa/glyphs_preview.png to check the shapes before a build).

Units: a glyph lives in the unit square [-0.5, 0.5]^2, y up, and fills about 0.8 of it.
sd < 0 inside. Our own simple pictograms (brief: ankh, scarab, lotus, wing, sun,
hourglass, waves, pyramids, eye), drawn from basic shapes, nothing traced.

outline(sd_fn) -> list of closed loops [(N, 2) arrays], simplified, ready for
mathutils.geometry.tessellate_polygon (which fills nested loops as holes).
"""
import math
import numpy as np

# ----------------------------------------------------------------- SDF primitives


def circle(x, y, cx, cy, r):
    return np.hypot(x - cx, y - cy) - r


def ellipse(x, y, cx, cy, rx, ry):
    """Approximate SDF (exact on the axes, good enough for a zero contour)."""
    k = np.hypot((x - cx) / rx, (y - cy) / ry)
    return (k - 1.0) * min(rx, ry)


def capsule(x, y, ax, ay, bx, by, r):
    px, py, dx, dy = x - ax, y - ay, bx - ax, by - ay
    t = np.clip((px * dx + py * dy) / (dx * dx + dy * dy + 1e-12), 0, 1)
    return np.hypot(px - dx * t, py - dy * t) - r


def polyline(x, y, pts, r):
    d = None
    for a, b in zip(pts[:-1], pts[1:]):
        s = capsule(x, y, a[0], a[1], b[0], b[1], r)
        d = s if d is None else np.minimum(d, s)
    return d


def polygon(x, y, pts):
    """Exact SDF of a simple polygon (after Inigo Quilez's sdPolygon)."""
    v = np.asarray(pts, float)
    d = (x - v[0, 0]) ** 2 + (y - v[0, 1]) ** 2
    s = np.ones_like(x)
    n = len(v)
    j = n - 1
    for i in range(n):
        ex, ey = v[j, 0] - v[i, 0], v[j, 1] - v[i, 1]
        wx, wy = x - v[i, 0], y - v[i, 1]
        t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey), 0, 1)
        bx, by = wx - ex * t, wy - ey * t
        d = np.minimum(d, bx * bx + by * by)
        c1 = y >= v[i, 1]
        c2 = y < v[j, 1]
        c3 = ex * wy > ey * wx
        flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
        s = np.where(flip, -s, s)
        j = i
    return s * np.sqrt(d)


def box(x, y, cx, cy, hx, hy, r=0.0):
    qx, qy = np.abs(x - cx) - hx + r, np.abs(y - cy) - hy + r
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


def vesica(x, y, cx, cy, w, h, rot=0.0):
    """Pointed oval (two circle arcs), half-width w, half-height h, rotated by rot (radians,
    counter-clockwise from 'pointing up')."""
    c, s = math.cos(-rot), math.sin(-rot)
    lx, ly = (x - cx) * c - (y - cy) * s, (x - cx) * s + (y - cy) * c
    R = (h * h + w * w) / (2 * w)
    return np.maximum(circle(lx, ly, -(R - w), 0, R), circle(lx, ly, R - w, 0, R))


def union(*ds):
    out = ds[0]
    for d in ds[1:]:
        out = np.minimum(out, d)
    return out


def cut(a, b):
    return np.maximum(a, -b)


def rot_pts(pts, ang, cx=0.0, cy=0.0):
    c, s = math.cos(ang), math.sin(ang)
    return [(cx + px * c - py * s, cy + px * s + py * c) for px, py in pts]

# ----------------------------------------------------------------- the glyphs


def g_ankh(x, y):
    loop = ellipse(x, y, 0.0, 0.215, 0.17, 0.19)
    hole = ellipse(x, y, 0.0, 0.23, 0.075, 0.1)
    ring = cut(loop, hole)
    bar = box(x, y, 0.0, 0.0, 0.29, 0.068, 0.02)
    stem = polygon(x, y, [(-0.075, 0.04), (0.075, 0.04), (0.115, -0.42), (-0.115, -0.42)])
    return union(ring, bar, stem)


def g_scarab(x, y):
    body = ellipse(x, y, 0.0, -0.08, 0.19, 0.25)
    thorax = ellipse(x, y, 0.0, 0.16, 0.15, 0.08)
    head = ellipse(x, y, 0.0, 0.27, 0.085, 0.055)
    split = box(x, y, 0.0, -0.09, 0.014, 0.2)
    neck = box(x, y, 0.0, 0.215, 0.2, 0.012)
    shell = cut(union(body, thorax, head), union(split, neck))
    legs = []
    for sx in (-1, 1):
        legs.append(polyline(x, y, [(sx * 0.14, 0.14), (sx * 0.27, 0.2), (sx * 0.31, 0.32)], 0.026))
        legs.append(polyline(x, y, [(sx * 0.17, 0.0), (sx * 0.31, 0.02), (sx * 0.37, -0.05)], 0.026))
        legs.append(polyline(x, y, [(sx * 0.15, -0.2), (sx * 0.27, -0.28), (sx * 0.3, -0.39)], 0.026))
        legs.append(polyline(x, y, [(sx * 0.04, 0.31), (sx * 0.1, 0.38), (sx * 0.08, 0.43)], 0.022))
    return union(shell, *legs)


def g_lotus(x, y):
    petals = [vesica(x, y, 0.0, 0.07, 0.085, 0.27)]
    for sx in (-1, 1):
        petals.append(vesica(x, y, sx * 0.15, 0.02, 0.07, 0.22, -sx * 0.55))
        petals.append(vesica(x, y, sx * 0.26, -0.07, 0.055, 0.17, -sx * 1.05))
    cup = cut(ellipse(x, y, 0.0, -0.2, 0.26, 0.11), box(x, y, 0.0, -0.08, 0.4, 0.07))
    stem = box(x, y, 0.0, -0.34, 0.03, 0.08)
    base = box(x, y, 0.0, -0.41, 0.15, 0.025, 0.012)
    return union(*petals, cup, stem, base)


def stroke(x, y, pts, r0, r1, step=0.008):
    """A stroke whose radius tapers from r0 to r1 along the polyline (dense circles)."""
    P = np.asarray(pts, float)
    seg = np.hypot(*np.diff(P, axis=0).T)
    L = np.concatenate([[0], np.cumsum(seg)])
    d = None
    for t in np.arange(0, L[-1] + 1e-9, step):
        i = min(np.searchsorted(L, t, side="right") - 1, len(seg) - 1)
        f = (t - L[i]) / max(seg[i], 1e-9)
        cx, cy = P[i] + (P[i + 1] - P[i]) * f
        r = r0 + (r1 - r0) * t / L[-1]
        c = np.hypot(x - cx, y - cy) - r
        d = c if d is None else np.minimum(d, c)
    return d


def g_wing(x, y):
    # an outspread wing pointing right: four feather rows rising toward the tip, the top
    # one (the coverts) the longest, tapering to points, joined in a rounded shoulder (left)
    rows = []
    for y0, x1 in ((0.14, 0.43), (-0.025, 0.31), (-0.19, 0.18), (-0.355, 0.04)):
        pts = [(t, y0 + 0.14 * ((t + 0.36) / 0.79) ** 1.6) for t in np.linspace(-0.36, x1, 8)]
        rows.append(stroke(x, y, pts, 0.07, 0.042))
    shoulder = ellipse(x, y, -0.3, -0.1, 0.13, 0.31)
    return union(shoulder, *rows)


def g_sun(x, y):
    disk = circle(x, y, 0.0, 0.0, 0.17)
    rays = []
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 2
        L = 0.45 if k % 2 == 0 else 0.38
        pts = [(0.235, -0.075), (0.235, 0.075), (L, 0.0)]
        rays.append(polygon(x, y, rot_pts(pts, a)))
    return union(disk, *rays)


def g_hourglass(x, y):
    top = box(x, y, 0.0, 0.37, 0.25, 0.04, 0.015)
    bot = box(x, y, 0.0, -0.37, 0.25, 0.04, 0.015)
    up = polygon(x, y, [(-0.19, 0.33), (0.19, 0.33), (0.035, 0.03), (-0.035, 0.03)])
    dn = polygon(x, y, [(-0.035, -0.03), (0.035, -0.03), (0.19, -0.33), (-0.19, -0.33)])
    neck = box(x, y, 0.0, 0.0, 0.035, 0.05)
    return union(top, bot, up, dn, neck)


def g_waves(x, y):
    d = None
    for y0 in (0.23, 0.0, -0.23):
        pts = [(xx, y0 + 0.065 * math.sin(2 * math.pi * (xx + 0.39) / 0.26)) for xx in np.linspace(-0.36, 0.36, 19)]
        s = polyline(x, y, pts, 0.058)
        d = s if d is None else np.minimum(d, s)
    return d


def g_pyramids(x, y):
    big = polygon(x, y, [(-0.42, -0.29), (0.1, -0.29), (-0.16, 0.25)])
    small = polygon(x, y, [(0.13, -0.29), (0.42, -0.29), (0.275, 0.01)])
    ground = box(x, y, 0.0, -0.335, 0.43, 0.03, 0.012)
    sunk = circle(x, y, 0.29, 0.29, 0.075)
    return union(big, small, ground, sunk)


def g_eye(x, y):
    outer = vesica(x, y, 0.0, 0.04, 0.17, 0.4, math.pi / 2)
    inner = vesica(x, y, 0.0, 0.04, 0.1, 0.31, math.pi / 2)
    almond = cut(outer, inner)
    pupil = circle(x, y, 0.0, 0.04, 0.085)
    brow = polyline(x, y, [(-0.36, 0.25), (-0.15, 0.3), (0.15, 0.3), (0.38, 0.24)], 0.035)
    tear = polyline(x, y, [(-0.02, -0.12), (-0.03, -0.24), (-0.07, -0.36)], 0.032)
    curl = polyline(x, y, [(0.06, -0.12), (0.16, -0.25), (0.26, -0.27), (0.29, -0.2)], 0.03)
    return union(almond, pupil, brow, tear, curl)


GLYPHS = [("ankh", g_ankh), ("scarab", g_scarab), ("lotus", g_lotus), ("wing", g_wing), ("sun", g_sun),
          ("hourglass", g_hourglass), ("waves", g_waves), ("pyramids", g_pyramids), ("eye", g_eye)]
BY_NAME = dict(GLYPHS)

# ----------------------------------------------------------------- contours


def _sample(fn, res, lo=-0.56, hi=0.56):
    xs = np.linspace(lo, hi, res)
    X, Y = np.meshgrid(xs, xs)
    return xs, fn(X, Y)


def _march(xs, D):
    """Marching squares on D (rows = y, cols = x) at level 0. Returns closed loops of points.
    Ambiguous saddles are split by the centre value."""
    n = len(xs)
    h = xs[1] - xs[0]

    def pt(i, j, edge):
        # edge 0 bottom (i,j)-(i,j+1), 1 right (i,j+1)-(i+1,j+1), 2 top (i+1,j)-(i+1,j+1), 3 left (i,j)-(i+1,j)
        if edge == 0:
            a, b = D[i, j], D[i, j + 1]
            t = a / (a - b)
            return ("h", i, j), (xs[j] + t * h, xs[i])
        if edge == 2:
            a, b = D[i + 1, j], D[i + 1, j + 1]
            t = a / (a - b)
            return ("h", i + 1, j), (xs[j] + t * h, xs[i + 1])
        if edge == 3:
            a, b = D[i, j], D[i + 1, j]
            t = a / (a - b)
            return ("v", i, j), (xs[j], xs[i] + t * h)
        a, b = D[i, j + 1], D[i + 1, j + 1]
        t = a / (a - b)
        return ("v", i, j + 1), (xs[j + 1], xs[i] + t * h)

    # segments oriented so the inside (D < 0) is on the LEFT
    TABLE = {1: [(3, 0)], 2: [(0, 1)], 3: [(3, 1)], 4: [(1, 2)], 6: [(0, 2)], 7: [(3, 2)], 8: [(2, 3)],
             9: [(2, 0)], 11: [(2, 1)], 12: [(1, 3)], 13: [(1, 0)], 14: [(0, 3)]}
    nxt = {}
    pos = {}
    for i in range(n - 1):
        for j in range(n - 1):
            c = (int(D[i, j] < 0) * 1 + int(D[i, j + 1] < 0) * 2 + int(D[i + 1, j + 1] < 0) * 4
                 + int(D[i + 1, j] < 0) * 8)
            if c in (0, 15):
                continue
            if c == 5:
                ctr = (D[i, j] + D[i, j + 1] + D[i + 1, j] + D[i + 1, j + 1]) / 4
                segs = [(3, 2), (1, 0)] if ctr < 0 else [(3, 0), (1, 2)]
            elif c == 10:
                ctr = (D[i, j] + D[i, j + 1] + D[i + 1, j] + D[i + 1, j + 1]) / 4
                segs = [(0, 3), (2, 1)] if ctr < 0 else [(0, 1), (2, 3)]
            else:
                segs = TABLE[c]
            for ea, eb in segs:
                ka, pa = pt(i, j, ea)
                kb, pb = pt(i, j, eb)
                pos[ka], pos[kb] = pa, pb
                nxt[ka] = kb
    loops = []
    seen = set()
    for k0 in list(nxt):
        if k0 in seen:
            continue
        loop, k = [], k0
        while k not in seen and k in nxt:
            seen.add(k)
            loop.append(pos[k])
            k = nxt[k]
        if len(loop) >= 3:
            loops.append(np.array(loop))
    return loops


def _rdp(P, eps):
    """Douglas-Peucker on an open polyline."""
    if len(P) < 3:
        return P
    a, b = P[0], P[-1]
    ab = b - a
    L = np.hypot(*ab)
    if L < 1e-12:
        d = np.hypot(*(P - a).T)
    else:
        d = np.abs(ab[0] * (P[:, 1] - a[1]) - ab[1] * (P[:, 0] - a[0])) / L
    i = int(np.argmax(d))
    if d[i] > eps:
        return np.vstack([_rdp(P[:i + 1], eps)[:-1], _rdp(P[i:], eps)])
    return np.vstack([a, b])


def simplify_loop(L, eps):
    # split the closed loop at its two farthest-apart points, simplify both halves
    i0 = 0
    d = np.hypot(*(L - L[i0]).T)
    i1 = int(np.argmax(d))
    A = np.vstack([L[i0:i1 + 1]])
    B = np.vstack([L[i1:], L[:1]])
    out = np.vstack([_rdp(A, eps)[:-1], _rdp(B, eps)[:-1]])
    return out


def area(L):
    x, y = L[:, 0], L[:, 1]
    return 0.5 * float(np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y))


def outline(fn, res=180, eps=0.0055, min_area=2e-4):
    xs, D = _sample(fn, res)
    loops = _march(xs, D)
    out = []
    for L in loops:
        if abs(area(L)) < min_area:
            continue
        S = simplify_loop(L, eps)
        if len(S) >= 3 and abs(area(S)) >= min_area:
            out.append(S)
    return out


def inside(L, p):
    """Even-odd point in polygon."""
    x, y = p
    c = False
    n = len(L)
    for i in range(n):
        x0, y0 = L[i]
        x1, y1 = L[(i + 1) % n]
        if (y0 > y) != (y1 > y) and x < x0 + (y - y0) * (x1 - x0) / (y1 - y0):
            c = not c
    return c


def grad(fn, P, h=1e-3):
    """Unit outward gradient of the SDF at points P (N, 2)."""
    x, y = P[:, 0], P[:, 1]
    gx = (fn(x + h, y) - fn(x - h, y)) / (2 * h)
    gy = (fn(x, y + h) - fn(x, y - h)) / (2 * h)
    g = np.stack([gx, gy], 1)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


if __name__ == "__main__":
    import os
    from PIL import Image, ImageDraw
    here = os.path.dirname(os.path.abspath(__file__))
    S = 260
    im = Image.new("RGB", (S * 5, S * 2), (226, 184, 106))
    dr = ImageDraw.Draw(im)
    items = GLYPHS + [("ankh_plaque", g_ankh)]
    tot = 0
    for k, (name, fn) in enumerate(items):
        ox, oy = (k % 5) * S, (k // 5) * S
        xs, D = _sample(fn, S, -0.5, 0.5)
        mask = (D < 0)[::-1]
        px = np.array(im)
        sub = px[oy:oy + S, ox:ox + S]
        sub[mask] = (123, 78, 38)
        px[oy:oy + S, ox:ox + S] = sub
        im = Image.fromarray(px)
        dr = ImageDraw.Draw(im)
        loops = outline(fn)
        nv = sum(len(L) for L in loops)
        tot += nv
        for L in loops:
            pts = [(ox + (p[0] + 0.5) * S, oy + (0.5 - p[1]) * S) for p in L]
            dr.line(pts + [pts[0]], fill=(31, 122, 120), width=2)
        dr.text((ox + 6, oy + 6), "%s %d loops %d v" % (name, len(loops), nv), fill=(20, 20, 20))
    os.makedirs(os.path.join(os.path.dirname(here), "_qa"), exist_ok=True)
    out = os.path.join(os.path.dirname(here), "_qa", "glyphs_preview.png")
    im.save(out)
    print("GLYPHS_PREVIEW", out, "total verts", tot)
