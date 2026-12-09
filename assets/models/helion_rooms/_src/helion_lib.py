"""helion_lib.py -- build library for the zone 2 "Helion Sands" ROOM DRESSING set
(chests, sarcophagus, scaffold, gold piles, market stall, astrolabe, dice and cards,
throne, brazier). A COPY of assets/models/quais_decor/_src/decor_lib.py (the proven
zone 1 pipeline, itself forked from quais_props/_src/quais_lib.py), kept here so the
two kits never share a file. Helion additions: the sandstone / lapis-teal / brass
palette of docs/design/zone2-helion-sands.md section 2, a sand grade class, and the
paint patterns and stamps of our own motifs (8-ray sun, scarab, triangle frieze,
coins, gems, dice pips, the sarcophagus mask). The decor_lib notes follow.

Forked from assets/models/quais_props/_src/quais_lib.py (same
look, same painter); the differences are listed here.

Runs inside headless Blender (5.2). Every asset is a re-runnable build script
(game-asset-modeling: "every form decision lives in the build script").

Conventions (record once, hold constant):
  * 1 Blender unit = 1 Roblox stud. Z up.
  * Blender +Y is the prop's FRONT. The exporters map Blender (x, y, z) to
    Roblox (x, z, -y) (a rotation, det +1), so the front faces Roblox -Z
    (a MeshPart's LookVector) and +X stays +X.
  * Pivots (the Blender origin = the model origin):
      wall    : back face on Blender y = 0 (Roblox Z = 0), origin at the back centre
      ceiling : top on z = 0, origin at the top centre, the prop hangs below
      floor   : base on z = 0, origin at the bottom centre
  * One mesh and one material per prop, but ONE painted atlas for the WHOLE
    set (one image upload): every prop's UV islands are packed together into
    one 0-1 square, then each prop paints only its own texels.

Changes from quais_lib: no scene reset per asset (all props live in one scene
for the shared pack), pivot-aware hidden-face shrinking, a tapered tube
primitive, AO/edge bakes that hide the other props, new paint patterns (cloth,
cork, coral, shell, barnacle, seaweed), paint() returns raw texels and a
grade-class index so the set can be pre-graded for the place per material.

Colour is PAINTED, not projected (roblox-3d-model, stage 4b): every texel of
the asset's own UV layout is rasterised back to its 3D point, normal and part,
and a short stack of rules colours it. Edge guides come from the geometry
itself (uv-guided-texturing): chamfer faces are tagged when they are made,
a Cycles AO bake marks concave folds, and a Cycles bevel-node bake marks every
edge, so convex turns get the light brush and folds the dark one.
"""
import bpy, bmesh, math, os, sys, json, time
import numpy as np
from mathutils import Vector, Matrix

GAM = r"C:/Users/ralph/.claude/skills/game-asset-modeling/scripts"
if GAM not in sys.path:
    sys.path.insert(0, GAM)
import gam  # noqa: E402  (bmesh primitives, uv_pack, shading, bake, mesh_report)

KIT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # .../quais_props
os.environ.setdefault("GAM_BAKE_THREADS", "6")

# ----------------------------------------------------------------- colour


def hexs(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def s2l(c):
    c = np.asarray(c, dtype=np.float64)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def l2s(c):
    c = np.clip(np.asarray(c, dtype=np.float64), 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def lin(h):
    return s2l(hexs(h))


# The zone palette (sRGB). Indigo iron, amber lamps, turquoise trim,
# limestone, warm wood. Gold is the rare-crate accent.
PAL = {
    "plank":      ("#C17F45", "#E8B276", "#8E5A31"),   # base, light, dark
    "frame":      ("#7E4B2A", "#B07A4C", "#55301A"),
    "gap":        ("#3A2414", "#5A3A22", "#24160C"),
    "iron":       ("#3A4396", "#A7B3FA", "#1F2357"),
    "turq":       ("#23B8AB", "#7DEBDF", "#147A72"),
    "stone":      ("#D9CBA6", "#F3EAD0", "#AE9C76"),
    "rope":       ("#DDAA5E", "#F7DC9C", "#94652C"),
    "gold":       ("#F7B928", "#FFEB8F", "#C97A12"),
    "goldframe":  ("#DB7414", "#FFB547", "#9E4A0A"),
    "goldcap":    ("#FFDD6E", "#FFFFFF", "#D18F16"),
    "gem":        ("#2CCFC0", "#D2FFF9", "#0F6A62"),
    "goldgap":    ("#7A3E0E", "#A55A1A", "#4E2606"),
    "glass":      ("#FFCF82", "#FFF8E6", "#F0A548"),   # brief: warm glass #FFCF82
    "brass":      ("#E3A940", "#FFE08A", "#A8701E"),
    # --- decor set additions
    "cloth":      ("#3D3880", "#6A64B8", "#221F52"),   # brief: indigo #3D3880
    "turqcloth":  ("#2ED6C8", "#9BF5EC", "#16877E"),   # brief: turquoise #2ED6C8
    "cork":       ("#C48E55", "#E9BE86", "#8A5B2E"),
    "coral":      ("#F2775C", "#FFC0A2", "#B23F3A"),   # pink-orange
    "teal":       ("#1FA89C", "#82EADF", "#0C5B55"),
    "rock":       ("#6B7BA3", "#A8B6D8", "#3A4469"),
    "shell":      ("#F1D9C2", "#FFF7EC", "#C98E78"),
    "barnacle":   ("#CBB794", "#DDCDAA", "#7A6A50"),   # warm sand-grey, no white
    "crater":     ("#46363C", "#76666A", "#1E1519"),   # the plates inside the opening: dark, reads deep
    "seaweed":    ("#3C9A62", "#A2DE8C", "#1C5A3F"),
    "chain":      ("#343C82", "#9AA6EE", "#1B1F4E"),
    "glassball":  ("#3FD9C9", "#E2FFFB", "#127C74"),
    "twine":      ("#BF925A", "#E8C690", "#7A5430"),
    "kelpbase":   ("#2E6B4C", "#62A676", "#173D2B"),
    "netfloat":   ("#A4532E", "#DA8A56", "#5E2A14"),   # darker red-brown cork: stands off the tan twine
    # --- Helion Sands (zone2-helion-sands.md section 2)
    "sand":       ("#E2B86A", "#F2CE84", "#B9783F"),   # sandstone #E2B86A, shaded #B9783F
    "sandjoint":  ("#B9783F", "#D9A25E", "#8A5428"),   # mortar and recesses in sandstone
    "lapis":      ("#1F7A78", "#4FB8AF", "#0E4645"),   # lapis-teal accent #1F7A78
    "hgold":      ("#DCA530", "#FFE89A", "#7A4A12"),   # brass and gold #D4A537
    "brightgold": ("#F2BE38", "#FFF0B0", "#9A5A10"),   # the vivid gold of the rare pieces (#FFD45A family)
    "tomblapis":  ("#33358F", "#6C70CC", "#1A1A52"),   # the tomb chest: lapis going purple
    "canvas":     ("#E6C88E", "#F6E0B0", "#AE8A52"),   # awning sand stripes
    "clay":       ("#C8683A", "#EE9C68", "#86391C"),
    "burlap":     ("#B98B52", "#E2BC84", "#6E4A24"),
    "grain":      ("#E9C46A", "#FFE7A6", "#B08A30"),
    "gemteal":    ("#2FD6C6", "#CFFFF8", "#0B5E58"),
    "gempurple":  ("#A64DFF", "#F2D6FF", "#4A1690"),
    "coal":       ("#3A2A26", "#FF9A3C", "#1A1210"),
    "facegold":   ("#EAB43E", "#FFE89A", "#94600F"),
    "coingold":   ("#EEB534", "#FFE38A", "#A5620C"),
    "spice":      ("#D9622B", "#F59A5E", "#8E3412"),   # a bowl of red-orange spice on the stall   # coin heaps: the warm coin gold of the concept sheet
}

# Grade class per style, for the place pre-grade (rule 49, studio_grade.py's
# idea, applied per MATERIAL instead of by a hue mask): the class index is
# written to a map next to the atlas and studio_grade.py turns it into factors.
#   1 wood   (0.75, 0.46)  the measured wood/rope grade of quais_props
#   2 warm   (0.88, 0.70)  brass, glass, coral: stay rich, as Crate_Gold did
#   3 pale   (0.95, 0.80)  shells and barnacles: a light touch
#   0 keep   (1.00, 1.00)  indigo, turquoise, iron, stone, seaweed: as painted
GRADE_CLASS = {
    "plank": 1, "frame": 1, "gap": 1, "rope": 1, "cork": 1, "twine": 1, "netfloat": 1,
    "brass": 2, "glass": 2, "coral": 2, "gold": 2,
    "shell": 3, "barnacle": 3,
    # Helion: wood-like goods take the wood grade; metals and clay the warm one; the
    # sandstone and the sand canvas a 'sand' class (grade.py class 4); lapis, purple and
    # gems stay as painted (class 0)
    "burlap": 1, "grain": 1,
    "hgold": 2, "brightgold": 2, "facegold": 2, "coingold": 2, "spice": 2, "clay": 2, "coal": 2,
    "sand": 4, "sandjoint": 4, "canvas": 4,
}

# ----------------------------------------------------------------- noise


def _hash3(ix, iy, iz):
    h = np.sin(ix * 127.1 + iy * 311.7 + iz * 74.7) * 43758.5453
    return h - np.floor(h)


def vnoise(p):
    """Value noise in [0, 1] at points p (N, 3)."""
    i = np.floor(p)
    f = p - i
    u = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = ((u[:, 0] if dx else 1 - u[:, 0]) * (u[:, 1] if dy else 1 - u[:, 1])
                     * (u[:, 2] if dz else 1 - u[:, 2]))
                out = out + w * _hash3(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz)
    return out


def fbm(p, octaves=3):
    a, s, t = 0.5, 1.0, 0.0
    for _ in range(octaves):
        t = t + a * vnoise(p * s)
        s *= 2.03
        a *= 0.5
    return t / (1 - 0.5 ** octaves)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def rnd(seed):
    return _hash3(np.float64(seed) * 1.37, np.float64(seed) * 0.71 + 3.1, 5.3)

# ----------------------------------------------------------------- the asset


class Asset:
    """bmesh under construction + its part table + its paint stamps.

    Faces carry two FACE int attributes:
      pid  = part index + 1 (0 = not yet assigned)
      edge = 1 on chamfer faces made by our bevels (painted as a convex turn)
    """

    def __init__(self, name, budget, dims, notes="", pivot="floor"):
        # no gam.reset() here: every prop of the set is built into ONE scene
        self.name, self.budget, self.dims, self.notes = name, budget, dims, notes
        self.pivot = pivot
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.L_pid = self.bm.faces.layers.int.new("pid")
        self.L_edge = self.bm.faces.layers.int.new("edge")
        self.parts = []
        self.stamps = []
        self.extra = {}

    # ---- parts
    def part(self, style, uv="planar", **kw):
        p = dict(style=style, uv=uv, **kw)
        p["id"] = len(self.parts)
        self.parts.append(p)
        return p

    def claim(self, part, faces=None):
        """Assign every unassigned face (or `faces`) to `part`."""
        fs = faces if faces is not None else [f for f in self.bm.faces if f[self.L_pid] == 0]
        for f in fs:
            f[self.L_pid] = part["id"] + 1
        return fs

    def faces_of(self, ids):
        ids = {i + 1 for i in ids}
        return [f for f in self.bm.faces if f[self.L_pid] in ids]

    def transform(self, ids, M):
        vs = list({v for f in self.faces_of(ids) for v in f.verts})
        bmesh.ops.transform(self.bm, matrix=M, verts=vs)

    # ---- chamfer
    def chamfer(self, edges, width):
        edges = [e for e in edges if e.is_valid and len(e.link_faces) == 2]
        if not edges or width <= 0:
            return []
        r = bmesh.ops.bevel(self.bm, geom=edges, offset=width, offset_type="OFFSET",
                            segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
        for f in r["faces"]:
            f[self.L_edge] = 1
        return r["faces"]

    # ---- primitives (all in studs)
    def cbox(self, part, lo, hi, c=0.0, skip=(), edge_filter=None):
        fs = gam.bm_box(self.bm, lo, hi, skip=skip)
        if c > 0:
            es = {e for f in fs for e in f.edges}
            if edge_filter:
                es = {e for e in es if edge_filter(e)}
            self.chamfer(list(es), c)
        return self.claim(part)

    def prism(self, part, poly, offset, c=0.0, front_only=True, skip_back=False):
        fs = gam.bm_prism(self.bm, poly, offset)
        off = Vector(offset).normalized()
        if c > 0:
            es = set()
            for f in fs:
                d = f.normal.dot(off)
                if d > 0.9 or (not front_only and d < -0.9):
                    es |= set(f.edges)
            self.chamfer(list(es), c)
        if skip_back:
            back = [f for f in self.bm.faces if f[self.L_pid] == 0 and f.normal.dot(off) < -0.9]
            bmesh.ops.delete(self.bm, geom=back, context="FACES_ONLY")
        return self.claim(part)

    def lathe(self, part, prof, n=16, center=(0.0, 0.0), phase=None, cap_bottom=True,
              cap_top=True, matrix=None):
        """Surface of revolution about Z from a (r, z) profile listed bottom to top.
        UVs in studs: u = arc length at the mean radius, v = profile length."""
        bm = self.bm
        cx, cy = center
        ph = (math.pi / n) if phase is None else phase
        rings = []
        for r, z in prof:
            if r <= 1e-6:
                rings.append([bm.verts.new((cx, cy, z))])
            else:
                rings.append([bm.verts.new((cx + r * math.cos(ph + 2 * math.pi * k / n),
                                            cy + r * math.sin(ph + 2 * math.pi * k / n), z))
                              for k in range(n)])
        acc = [0.0]
        for (r0, z0), (r1, z1) in zip(prof[:-1], prof[1:]):
            acc.append(acc[-1] + math.hypot(r1 - r0, z1 - z0))
        rm = max(0.05, sum(r for r, _ in prof) / len(prof))
        circ = 2 * math.pi * rm
        made = []
        for i in range(len(prof) - 1):
            a, b = rings[i], rings[i + 1]
            for k in range(n):
                j = (k + 1) % n
                u0, u1 = circ * k / n, circ * (k + 1) / n
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    vs, uvs = [a[0], b[j], b[k]], [((u0 + u1) / 2, acc[i]), (u1, acc[i + 1]), (u0, acc[i + 1])]
                elif len(b) == 1:
                    vs, uvs = [a[k], a[j], b[0]], [(u0, acc[i]), (u1, acc[i]), ((u0 + u1) / 2, acc[i + 1])]
                else:
                    vs, uvs = [a[k], a[j], b[j], b[k]], [(u0, acc[i]), (u1, acc[i]), (u1, acc[i + 1]), (u0, acc[i + 1])]
                dr, dz = prof[i + 1][0] - prof[i][0], prof[i + 1][1] - prof[i][1]
                am = ph + 2 * math.pi * (k + 0.5) / n
                outward = Vector((math.cos(am) * dz, math.sin(am) * dz, -dr))
                made.append(gam._face(bm, vs, outward, uvs))
        if cap_bottom and len(rings[0]) > 1:
            made.append(gam._face(bm, rings[0], (0, 0, -1), [(v.co.x, -v.co.y) for v in rings[0]]))
        if cap_top and len(rings[-1]) > 1:
            made.append(gam._face(bm, rings[-1], (0, 0, 1), [(v.co.x, v.co.y) for v in rings[-1]]))
        for f in made:          # profiles that go inward (rims, lids) need a local outward test
            f.normal_update()
        if matrix is not None:
            bmesh.ops.transform(bm, matrix=matrix, verts=list({v for f in made for v in f.verts}))
        fs = self.claim(part)
        part.setdefault("circ", circ)
        return fs

    def sweep(self, part, pts, r, n=6, cap0=True, cap1=True):
        gam.bm_sweep(self.bm, pts, r, n=n, cap0=cap0, cap1=cap1)
        part.setdefault("circ", 2 * math.pi * r)
        return self.claim(part)

    def tube(self, part, pts, radii, n=6, cap0=False, tip=None, phase=0.0):
        """Tapered tube along a polyline (coral branches, oar shafts). radii: one per point.
        tip: None = open end; a float = close the far end with a cone to a point `tip`
        studs beyond the last ring (a rounded branch end). UVs in studs: u around at the
        local circumference, v = distance along."""
        bm = self.bm
        P = [Vector(p) for p in pts]
        T, N = gam._frames(P)
        rings = []
        for p, t, nn, r in zip(P, T, N, radii):
            bn = t.cross(nn)
            rings.append([bm.verts.new(p + (nn * math.cos(a) + bn * math.sin(a)) * r)
                          for a in (phase + 2 * math.pi * k / n for k in range(n))])
        dist = [0.0]
        for a, b in zip(P[:-1], P[1:]):
            dist.append(dist[-1] + (b - a).length)
        rm = max(1e-3, sum(radii) / len(radii))
        circ = 2 * math.pi * rm
        for i in range(len(P) - 1):
            mid = (P[i] + P[i + 1]) / 2
            for k in range(n):
                j = (k + 1) % n
                u0, u1 = circ * k / n, circ * (k + 1) / n
                gam._face(bm, [rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]], ("from", mid),
                          [(u0, dist[i]), (u1, dist[i]), (u1, dist[i + 1]), (u0, dist[i + 1])])
        if cap0:
            gam._face(bm, rings[0], -T[0], [((v.co - P[0]).dot(N[0]), (v.co - P[0]).dot(T[0].cross(N[0])))
                                            for v in rings[0]])
        if tip is not None:
            apex = bm.verts.new(P[-1] + T[-1] * tip)
            for k in range(n):
                j = (k + 1) % n
                u0, u1 = circ * k / n, circ * (k + 1) / n
                gam._face(bm, [rings[-1][k], rings[-1][j], apex], ("from", P[-1] - T[-1] * 0.01),
                          [(u0, dist[-1]), (u1, dist[-1]), ((u0 + u1) / 2, dist[-1] + tip)])
        part.setdefault("circ", circ)
        return self.claim(part)

    def drop(self, pred):
        """Delete unassigned-or-any faces matching pred(face) (hidden contact faces)."""
        fs = [f for f in self.bm.faces if pred(f)]
        bmesh.ops.delete(self.bm, geom=fs, context="FACES")
        return len(fs)

    def ring(self, part, center, R, r, n_major=14, n_minor=6, axis="Z"):
        c = Vector(center)
        pts = []
        for k in range(n_major + 1):
            a = 2 * math.pi * k / n_major
            if axis == "Z":
                d = Vector((math.cos(a), math.sin(a), 0))
            elif axis == "X":
                d = Vector((0, math.cos(a), math.sin(a)))
            else:
                d = Vector((math.cos(a), 0, math.sin(a)))
            pts.append(c + d * R)
        return self.sweep(part, pts, r, n=n_minor, cap0=False, cap1=False)

    # ---- stamps (painted marks in 3D)
    def stamp(self, kind, pos, normal, up, size, pids=None, **kw):
        n = Vector(normal).normalized()
        u = Vector(up)
        u = (u - n * u.dot(n)).normalized()
        self.stamps.append(dict(kind=kind, pos=tuple(pos), n=tuple(n), up=tuple(u),
                                right=tuple(u.cross(n)), size=size, pids=pids, **kw))

    # ---- finish geometry
    def build_object(self):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
        # planar UVs (studs) for every part flagged so; tubes keep their own
        bm.faces.index_update()
        cap_aux = {}
        for f in bm.faces:
            p = self.parts[f[self.L_pid] - 1] if f[self.L_pid] > 0 else None
            if p is None:
                raise SystemExit("face with no part")
            f.normal_update()
            if p["uv"] != "planar":
                # primitive (stud) UVs stay, except faces they leave degenerate:
                # sweep end caps get a collinear UV fan (zero UV area -> a smear,
                # and Blender's UV overlap test flags them). Project those flat.
                ls = f.loops
                a_uv = 0.0
                for k in range(1, len(ls) - 1):
                    a, b, c = ls[0][self.uv].uv, ls[k][self.uv].uv, ls[k + 1][self.uv].uv
                    a_uv += abs((b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)) / 2
                if a_uv > 0.05 * f.calc_area():
                    continue
                # the aux layer keeps the original (degenerate) coords: the cap then
                # takes the rope colour at its end of the tube (fray, whipping) and
                # not a random spot of the twist pattern
                cap_aux[f.index] = [tuple(l[self.uv].uv) for l in f.loops]
            nn = f.normal
            t = Vector((0, 0, 1)).cross(nn)
            if t.length < 0.3:
                t = Vector((1, 0, 0))
            t.normalize()
            b = nn.cross(t)
            for l in f.loops:
                l[self.uv].uv = (l.vert.co.dot(t), l.vert.co.dot(b))
        ob = gam.obj_from_bm(self.name + "_mesh", bm)
        self.bm = None
        me = ob.data
        mat = bpy.data.materials.new("M_" + self.name)
        mat.use_nodes = True
        me.materials.append(mat)
        self._shade(ob)
        me = ob.data
        self._smart_uv(ob)
        # keep the stud UVs as an aux layer (rope twist, staves) before packing
        aux = me.uv_layers.new(name="UVm")
        src = me.uv_layers["UVMap"]
        buf = np.zeros(len(me.loops) * 2)
        src.data.foreach_get("uv", buf)
        aux.data.foreach_set("uv", buf)
        for fi, uvs in cap_aux.items():
            for li, c in zip(me.polygons[fi].loop_indices, uvs):
                aux.data[li].uv = c
        self.cap_faces = len(cap_aux)
        me.uv_layers.active = src
        src.active_render = True
        self._split_tubes(ob)
        self.obj = ob
        return ob

    def _split_tubes(self, ob, L=2.4):
        """A 25-stud rope is one island 25 x 1 studs and packs tiny. Cut every tube
        into L-stud islands (UVMap only; the aux layer keeps the twist continuous)."""
        me = ob.data
        pidv = np.zeros(len(me.polygons), np.int64)
        me.attributes["pid"].data.foreach_get("value", pidv)
        uv, ux = me.uv_layers["UVMap"].data, me.uv_layers["UVm"].data
        for p in me.polygons:
            part = self.parts[pidv[p.index] - 1]
            if part.get("pattern") != "rope" or len(p.loop_indices) != 4:
                continue
            li = list(p.loop_indices)
            chunk = math.floor(min(ux[i].uv.y for i in li) / L + 1e-6)
            if chunk <= 0:
                continue
            for i in li:
                uv[i].uv = (uv[i].uv.x + chunk * (part.get("circ", 1.0) + 1.0), uv[i].uv.y - chunk * L)

    def _shade(self, ob, angle=36.0):
        """gam.shade_hard_surface, except ropes shade fully smooth (a 6-sided tube
        should read round, not as a hexagonal bar)."""
        me = ob.data
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(angle))
        pidv = np.zeros(len(me.polygons), np.int64)
        me.attributes["pid"].data.foreach_get("value", pidv)
        soft = {p["id"] + 1 for p in self.parts if p.get("pattern") == "rope"}
        # decor: turned and swept parts (uv "prim": lathes, tubes) shade ROUND inside the
        # part up to smooth_angle (a 6- or 7-sided turning reads as a hex nut otherwise),
        # while profile corners (90 deg: a roof, a wheel rim's edges) and the seam with
        # another part (a barnacle's crater rim) stay hard
        within = {p["id"] + 1: math.cos(math.radians(p.get("smooth_angle", 62.0 if p["uv"] == "prim" else 0.0)))
                  for p in self.parts}
        sharp = me.attributes.get("sharp_edge")
        if sharp is not None:
            e2f = {}
            for p in me.polygons:
                for ek in p.edge_keys:
                    e2f.setdefault(ek, []).append(p.index)
            ek_index = {e.key: e.index for e in me.edges}
            for ek, fs in e2f.items():
                if len(fs) != 2:
                    continue
                a, b = pidv[fs[0]], pidv[fs[1]]
                if a in soft and b in soft:
                    sharp.data[ek_index[ek]].value = False
                elif a == b and within[a] < 0.999:
                    if me.polygons[fs[0]].normal.dot(me.polygons[fs[1]].normal) > within[a]:
                        sharp.data[ek_index[ek]].value = False
        m = ob.modifiers.new("WN", "WEIGHTED_NORMAL")
        m.keep_sharp = True
        m.mode = "FACE_AREA"
        gam.apply_modifiers(ob)

    def _smart_uv(self, ob, angle=52.0):
        """Boxy parts: Smart UV Project (a chamfer joins the faces either side of it, so
        the paint flows across the fold and far fewer islands pay a margin), then scale
        those islands back to studs so the whole asset packs at ONE density."""
        me = ob.data
        pidv = np.zeros(len(me.polygons), np.int64)
        me.attributes["pid"].data.foreach_get("value", pidv)
        planar = np.array([self.parts[i - 1]["uv"] == "planar" for i in pidv])
        if not planar.any():
            return
        sel = planar.astype(bool)
        gam.select_only([ob], active=ob)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_mode(type="FACE")
        bm = bmesh.from_edit_mesh(me)
        bm.faces.ensure_lookup_table()
        for f in bm.faces:
            f.select_set(False)
        for f in bm.faces:
            if sel[f.index]:
                f.select_set(True)
        bmesh.update_edit_mesh(me)
        bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=0.0, area_weight=0.0,
                                 correct_aspect=True, scale_to_bounds=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        me = ob.data
        uv = me.uv_layers["UVMap"].data
        a3 = auv = 0.0
        loops = []
        for p in me.polygons:
            if not sel[p.index]:
                continue
            li = list(p.loop_indices)
            loops += li
            a3 += p.area
            for k in range(1, len(li) - 1):
                a, b, c = uv[li[0]].uv, uv[li[k]].uv, uv[li[k + 1]].uv
                auv += abs((b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)) / 2
        f = math.sqrt(a3 / max(auv, 1e-12))
        for i in loops:
            uv[i].uv = uv[i].uv * f

    def _shrink_hidden(self, ob):
        """Spend few texels where nobody looks: faces lying on the ground facing down,
        and parts flagged uv_scale (the recess panels under the crate planks)."""
        me = ob.data
        pidv = np.zeros(len(me.polygons), np.int64)
        me.attributes["pid"].data.foreach_get("value", pidv)
        uv = me.uv_layers["UVMap"].data
        n = 0
        # Helion: a part's uv_scale scales ALL its UVs about one point (islands stay whole,
        # so a part can also get MORE texels: the coin heaps, the chest fronts, the dice);
        # the per-face shrink below is only for faces nobody sees
        for p in me.polygons:
            g = self.parts[pidv[p.index] - 1].get("uv_scale", 1.0)
            if abs(g - 1.0) > 1e-6:
                for i in p.loop_indices:
                    uv[i].uv = uv[i].uv * g
        for p in me.polygons:
            part = self.parts[pidv[p.index] - 1]
            f = 1.0
            # only floor props have faces nobody sees under them; wall and ceiling
            # props hang above the eye and their undersides ARE seen
            if self.pivot == "floor" and p.normal.z < -0.95:
                f = min(f, 0.2 if p.center.z < 0.15 else 0.4)
            # wall props: faces turned to the wall (behind the prop) are rarely seen
            if self.pivot == "wall" and p.normal.y < -0.9:
                f = min(f, 0.3)
            # ceiling props: faces turned up to the ceiling
            if self.pivot == "ceiling" and p.normal.z > 0.95 and p.center.z > -0.15:
                f = min(f, 0.25)
            if abs(f - 1.0) < 1e-6:
                continue
            li = list(p.loop_indices)
            c = sum((uv[i].uv for i in li), Vector((0, 0))) / len(li)
            for i in li:
                uv[i].uv = c + (uv[i].uv - c) * f
            n += 1
        return n

    def pack(self, target_density=110.0, sizes=(256, 512, 1024), margin=0.005):
        ob = self.obj
        self._shrink_hidden(ob)
        gam.uv_pack(ob, margin_frac=margin)
        size, dens = gam.choose_texture_size(ob, target_density, sizes=sizes)
        self.tex_size, self.density = size, dens
        return size, dens


def pack_shared(assets, margin=0.006):
    """ONE atlas for the whole set: shrink each prop's hidden faces, then put every
    prop's mesh in edit mode at once (multi-object editing) and pack all their islands
    together with one uniform scale. The islands were authored in studs, so every prop
    lands at the same texel density. Returns {name: px/stud at 1 px}."""
    for a in assets:
        a._shrink_hidden(a.obj)
    obs = [a.obj for a in assets]
    for ob in obs:
        ob.data.uv_layers.active = ob.data.uv_layers["UVMap"]
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    gam.select_only(obs, active=obs[0])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, rotate_method="CARDINAL", scale=True, margin_method="FRACTION",
                            margin=margin, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    return {a.name: gam.texel_density(a.obj, 1) for a in assets}

# ----------------------------------------------------------------- bakes (Cycles)


def _cycles(samples):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.render.threads_mode = "FIXED"
    sc.render.threads = 6
    if sc.world is None:
        sc.world = bpy.data.worlds.new("bake_world")


def _img_to_np(img):
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    return px.reshape(h, w, 4)


class solo:
    """Hide every other mesh from render while one prop bakes: all the props of the
    set sit at the origin, so without this their geometry would shadow each other."""

    def __init__(self, ob):
        self.ob = ob

    def __enter__(self):
        self.prev = {o.name: o.hide_render for o in bpy.context.scene.objects}
        for o in bpy.context.scene.objects:
            o.hide_render = o is not self.ob
        return self

    def __exit__(self, *a):
        for o in bpy.context.scene.objects:
            if o.name in self.prev:
                o.hide_render = self.prev[o.name]


def bake_ao(ob, size, dist=0.55, samples=128):
    _cycles(samples)
    sc = bpy.context.scene
    sc.world.light_settings.distance = dist
    img = bpy.data.images.new("ao_" + ob.name, size, size, alpha=True, is_data=True)
    img.pixels.foreach_set(np.zeros(size * size * 4, np.float32))
    nt = ob.material_slots[0].material.node_tree
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img
    nt.nodes.active = t
    gam.select_only([ob], active=ob)
    bpy.ops.object.bake(type="AO", margin=4, use_clear=False)
    nt.nodes.remove(t)
    a = _img_to_np(img)
    return a[..., 0], a[..., 3] > 0


def bake_edges(ob, size, radius=0.07, samples=48):
    """Edge guide: 1 - dot(bevel-node normal, true normal). Lights up both convex
    turns and concave folds; the AO bake tells them apart afterwards."""
    _cycles(samples)
    img = bpy.data.images.new("edge_" + ob.name, size, size, alpha=True, is_data=True)
    img.pixels.foreach_set(np.zeros(size * size * 4, np.float32))
    mat = ob.material_slots[0].material
    nt = mat.node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    old = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].links else None
    bev = nt.nodes.new("ShaderNodeBevel")
    bev.samples = 12
    bev.inputs["Radius"].default_value = radius
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    nt.links.new(bev.outputs["Normal"], dot.inputs[0])
    nt.links.new(geo.outputs["True Normal"], dot.inputs[1])
    inv = nt.nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    nt.links.new(dot.outputs["Value"], inv.inputs[1])
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.use_clamp = True
    mul.inputs[1].default_value = 4.0
    nt.links.new(inv.outputs[0], mul.inputs[0])
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(mul.outputs[0], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img
    nt.nodes.active = t
    gam.select_only([ob], active=ob)
    bpy.ops.object.bake(type="EMIT", margin=4, use_clear=False)
    for nd in (bev, geo, dot, inv, mul, em, t):
        nt.nodes.remove(nd)
    if old:
        nt.links.new(old, out.inputs["Surface"])
    return _img_to_np(img)[..., 0]

# ----------------------------------------------------------------- rasteriser


def rasterise(ob, size):
    """Every texel of UVMap back to its triangle: position, normal, aux uv, tri id."""
    me = ob.data
    me.calc_loop_triangles()
    nt = len(me.loop_triangles)
    tl = np.zeros(nt * 3, np.int64)
    me.loop_triangles.foreach_get("loops", tl)
    tl = tl.reshape(nt, 3)
    tv = np.zeros(nt * 3, np.int64)
    me.loop_triangles.foreach_get("vertices", tv)
    tv = tv.reshape(nt, 3)
    tp = np.zeros(nt, np.int64)
    me.loop_triangles.foreach_get("polygon_index", tp)
    co = np.zeros(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    uv = np.zeros(len(me.loops) * 2)
    me.uv_layers["UVMap"].data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    ux = np.zeros(len(me.loops) * 2)
    me.uv_layers["UVm"].data.foreach_get("uv", ux)
    ux = ux.reshape(-1, 2)
    ln = np.zeros(len(me.loops) * 3)
    me.corner_normals.foreach_get("vector", ln)
    ln = ln.reshape(-1, 3)

    pos = np.zeros((size, size, 3))
    nrm = np.zeros((size, size, 3))
    aux = np.zeros((size, size, 2))
    tri = -np.ones((size, size), np.int64)
    own = -np.ones((size, size), np.int64)
    over = np.zeros((size, size), np.int32)
    P, N, T, X = co[tv], ln[tl], uv[tl] * size, ux[tl]
    for i in range(nt):
        a, b, c = T[i]
        x0 = max(int(np.floor(min(a[0], b[0], c[0]))) - 1, 0)
        x1 = min(int(np.ceil(max(a[0], b[0], c[0]))) + 1, size)
        y0 = max(int(np.floor(min(a[1], b[1], c[1]))) - 1, 0)
        y1 = min(int(np.ceil(max(a[1], b[1], c[1]))) + 1, size)
        if x1 <= x0 or y1 <= y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-12:
            continue
        w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / d
        w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / d
        w2 = 1.0 - w0 - w1
        strict = (w0 > 1e-4) & (w1 > 1e-4) & (w2 > 1e-4)
        m = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
        if not m.any():
            continue
        sl = (slice(y0, y1), slice(x0, x1))
        free = tri[sl] < 0
        mm = m & (free | strict)
        ww = np.stack([w0[mm], w1[mm], w2[mm]], axis=1)
        pos[sl][mm] = ww @ P[i]
        nn = ww @ N[i]
        nrm[sl][mm] = nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        aux[sl][mm] = ww @ X[i]
        ow = own[sl]
        over[sl][strict & (ow >= 0) & (tp[np.maximum(ow, 0)] != tp[i])] += 1
        own[sl][strict] = i
        tri[sl][mm] = i
    return dict(pos=pos, nrm=nrm, aux=aux, tri=tri, tri_poly=tp, overlap=int((over > 0).sum()))


def face_tables(ob):
    """Per polygon: part id, edge flag, face normal, grain axis (longest edge)."""
    me = ob.data
    npoly = len(me.polygons)
    pid = np.zeros(npoly, np.int64)
    me.attributes["pid"].data.foreach_get("value", pid)
    edg = np.zeros(npoly, np.int64)
    me.attributes["edge"].data.foreach_get("value", edg)
    fn = np.zeros(npoly * 3)
    me.polygons.foreach_get("normal", fn)
    fn = fn.reshape(-1, 3)
    grain = np.zeros((npoly, 3))
    cen = np.zeros((npoly, 3))
    for p in me.polygons:
        vs = [me.vertices[i].co for i in p.vertices]
        best, bl = None, -1
        for k in range(len(vs)):
            d = vs[(k + 1) % len(vs)] - vs[k]
            if d.length > bl:
                bl, best = d.length, d
        grain[p.index] = (best / max(bl, 1e-9))[:]
        cen[p.index] = p.center[:]
    return dict(pid=pid - 1, edge=edg, fn=fn, grain=grain, cen=cen)

# ----------------------------------------------------------------- painting


def dilate(rgb, hit, rounds=16):
    out, filled = rgb.copy(), hit.copy()
    for _ in range(rounds):
        acc = np.zeros_like(out)
        cnt = np.zeros(filled.shape)
        for ax, sh in ((0, 1), (0, -1), (1, 1), (1, -1)):
            acc += np.roll(np.where(filled[..., None], out, 0), sh, axis=ax)
            cnt += np.roll(filled.astype(np.float64), sh, axis=ax)
        grow = (~filled) & (cnt > 0)
        if not grow.any():
            break
        out[grow] = acc[grow] / cnt[grow][:, None]
        filled |= grow
    return out


def _mix(a, b, t):
    t = np.asarray(t)[..., None] if np.ndim(t) else t
    return a * (1 - t) + b * t


def wood_pattern(p, n, g, seed, cen, scale=1.0):
    """Hand-painted grain: a few long bold streaks along the board + broad tone."""
    g = g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
    a = np.cross(n, g)
    al = np.linalg.norm(a, axis=1, keepdims=True)
    endgrain = (al[:, 0] < 0.35)
    a = a / np.maximum(al, 1e-9)
    along = np.sum(p * g, axis=1)
    across = np.sum(p * a, axis=1)
    s = seed * 3.17
    warp = fbm(np.stack([along * 0.55 * scale, across * 2.2 * scale, s + np.zeros_like(along)], 1))
    streak = np.abs(np.sin((across * 4.2 * scale + warp * 2.6 + s) * math.pi))
    dark = 1 - smooth(0.0, 0.16, streak)                       # thin dark lines
    tone = fbm(np.stack([along * 0.35, across * 1.4, s + 7.0 + np.zeros_like(along)], 1), 2)
    # end grain: rings round the face centre
    r = np.linalg.norm(p - cen, axis=1)
    rings = 1 - smooth(0.0, 0.25, np.abs(np.sin(r * 14 + seed)))
    dark = np.where(endgrain, rings * 0.8, dark)
    return dark, tone


def paint(asset, ras, ft, ao, edge, extra_fn=None):
    """Compose the colour atlas in LINEAR light; returns linear rgb (H, W, 3)."""
    size = ao.shape[0]
    tri = ras["tri"]
    hit = tri >= 0
    poly = ras["tri_poly"][np.maximum(tri, 0)]
    idx = np.nonzero(hit)
    P = ras["pos"][idx]
    N = ras["nrm"][idx]
    pl = poly[idx]
    pid = ft["pid"][pl]
    FN = ft["fn"][pl]
    G = ft["grain"][pl]
    CEN = ft["cen"][pl]
    EF = ft["edge"][pl].astype(np.float64)
    AO = np.clip(ao[idx], 0, 1)
    ED = np.clip(edge[idx], 0, 1)
    AUX = ras["aux"][idx]
    lo = np.array(asset.obj.bound_box[0])
    hi = np.array(asset.obj.bound_box[6])
    zn = (P[:, 2] - lo[2]) / max(hi[2] - lo[2], 1e-6)

    col = np.zeros((len(P), 3))
    cls = np.zeros(len(P), np.int32)
    for part in asset.parts:
        m = pid == part["id"]
        if not m.any():
            continue
        st = part["style"]
        base, light, dark = (lin(h) for h in PAL[st])
        if "tint" in part:
            base = base * lin(part["tint"]) / lin("#808080") * 0.5 + base * 0.5
        p, n, fn = P[m], N[m], FN[m]
        k = len(p)
        seed = part["id"] + part.get("seed", 0)
        c = np.tile(base, (k, 1))
        # per-part value jitter, so boards read as separate boards
        j = (rnd(seed) - 0.5) * part.get("jitter", 0.14)
        c = c * (1 + j)
        kind = part.get("pattern", "")
        if kind == "wood":
            gm = np.tile(np.array(part["grain_axis"], float), (k, 1)) if "grain_axis" in part else G[m]
            dk, tone = wood_pattern(p, fn, gm, seed, CEN[m], part.get("grain_scale", 1.0))
            if "boards" in part:                       # board seams across a lid or deck
                ax, w = part["boards"]
                q = p @ np.array(ax, float) / w
                bid = np.floor(q)
                c = c * (1 + (rnd(bid * 7 + seed) - 0.5)[:, None] * 0.2)
                fr = q - bid
                seam = 1 - smooth(0.0, 0.06, np.minimum(fr, 1 - fr))
                c = _mix(c, dark * 0.55, seam * 0.9)
            c = _mix(c, dark, dk * part.get("grain", 0.55))
            c = c * (0.9 + 0.2 * tone[:, None])
            if part.get("sheen"):
                # a soft bright band across the boards: the "polished gold" read
                ph = np.sum(p * np.array([0.35, 0.35, 1.0]), axis=1)
                band = np.exp(-((np.mod(ph * 0.55 + seed * 0.13, 1.0) - 0.5) / 0.06) ** 2)
                c = _mix(c, light, band * part.get("sheen", 0.4))
        elif kind == "staves":
            nst = part.get("staves", 16)
            ang = np.arctan2(p[:, 1] - part.get("cy", 0), p[:, 0] - part.get("cx", 0))
            f = (ang / (2 * math.pi) * nst + part.get("stave_phase", 0.0)) % 1.0
            sid = np.floor((ang / (2 * math.pi) * nst + part.get("stave_phase", 0.0)) % nst)
            c = c * (1 + (rnd(sid * 3 + 11) - 0.5)[:, None] * 0.22)
            seam = 1 - smooth(0.0, 0.07, np.minimum(f, 1 - f))
            side = np.abs(fn[:, 2]) < 0.6
            c = np.where((side & (seam > 0))[:, None], _mix(c, dark * 0.7, seam * 0.85), c)
            dk, tone = wood_pattern(p, fn, np.tile([0, 0, 1.0], (k, 1)), seed, CEN[m])
            c = _mix(c, dark, dk * 0.35 * side)
            c = c * (0.92 + 0.16 * tone[:, None])
        elif kind == "rope":
            u = AUX[m][:, 0] / part.get("circ", 1.0)
            v = AUX[m][:, 1]
            tw = np.sin(2 * math.pi * (v * part.get("twist", 2.6) + u * 3.0))
            for v0, v1, key in part.get("aux_bands", ()):  # whipping: a dyed wrap near the end
                inb = ((v >= v0) & (v <= v1))[:, None]
                c = np.where(inb, np.tile(lin(PAL[key][0]), (k, 1)), c)
                tw = np.where(inb[:, 0], np.sin(2 * math.pi * (v * 9.0)), tw)
            groove = smooth(0.45, 0.9, -tw)
            c = _mix(c, dark, groove * part.get("groove", 0.8))
            c = _mix(c, light, smooth(0.5, 0.95, tw) * 0.5)
            if part.get("ribbon"):          # a flat net ribbon painted round: dark edges, light core
                uf = np.clip(AUX[m][:, 0] / part.get("ribbon_w", 0.1), 0, 1)
                c = c * (0.62 + 0.38 * np.sin(math.pi * uf))[:, None]
            if part.get("fray") is not None:              # lighter frayed tip, v in [a, b]
                a0, b0 = part["fray"]
                c = _mix(c, light, smooth(a0 - 0.02, a0 + 0.04, v) * (1 - smooth(b0 - 0.04, b0 + 0.02, v)) * 0.55)
        elif kind == "stone":
            b = fbm(p * 1.1 + seed, 3)
            spots = smooth(0.62, 0.7, fbm(p * 2.7 + 9 + seed, 2))
            tn = part.get("tone", 0.1)
            c = c * (1 - tn + 2 * tn * b[:, None])
            c = _mix(c, dark, spots * part.get("spots", 0.35))
        elif kind == "metal":
            b = fbm(p * 1.6 + seed, 2)
            c = c * (0.93 + 0.14 * b[:, None])
            if part.get("streak"):
                nh = n[:, :2] / np.maximum(np.linalg.norm(n[:, :2], axis=1, keepdims=True), 1e-6)
                side = np.clip(1 - np.abs(n[:, 2]) * 1.4, 0, 1)
                h = nh @ np.array([-0.3, 0.954])         # front-left: seen from the front and 3/4
                c = _mix(c, light, smooth(0.62, 0.95, h) * side * part["streak"])
                c = _mix(c, dark, smooth(0.55, 0.95, -h) * side * part["streak"] * 0.5)
        elif kind == "glass":
            # each pane glows from its own centre: warm white core, amber toward the frame
            gc = np.array(part.get("glow_center", (0, 0, 0)))
            off = p - gc
            pc = gc + fn * np.sum(off * fn, axis=1, keepdims=True)
            d = np.linalg.norm((p - pc) * np.array([1, 1, 0.8]), axis=1)
            R = part.get("glow_r", 0.6)
            c = _mix(np.tile(light, (k, 1)), np.tile(base, (k, 1)), smooth(0.08 * R, 0.75 * R, d))
            c = _mix(c, dark, smooth(0.7 * R, 1.0 * R, d) * 0.55)
        elif kind == "gold":
            b = fbm(p * 1.3 + seed, 2)
            c = c * (0.95 + 0.1 * b[:, None])
            # soft vertical sheen band, the "shiny" read
            sheen = np.exp(-((zn[m] - 0.62) / 0.12) ** 2)
            c = _mix(c, light, sheen * 0.35 * (np.abs(fn[:, 2]) < 0.5))
        # ---------------------------------------------------------- decor patterns
        elif kind == "cloth":
            tone = fbm(np.c_[p[:, 0] * 0.6, p[:, 2] * 0.35, np.full(k, seed + 2.0)], 3)
            c = c * (0.9 + 0.2 * tone[:, None])
            weave = np.sin(p[:, 0] * 2 * math.pi / 0.16) * np.sin(p[:, 2] * 2 * math.pi / 0.16)
            c = c * (0.975 + 0.05 * weave[:, None])
            # painted fold shading: light from the upper left, as the scene key
            fold = n[:, 0]
            c = _mix(c, light, np.clip(-fold * 1.6, 0, 1) * part.get("fold_light", 0.32))
            c = _mix(c, dark, np.clip(fold * 1.6, 0, 1) * part.get("fold_dark", 0.4))
        elif kind == "cork":
            tone = fbm(p * 2.2 + seed, 2)
            spots = smooth(0.6, 0.72, fbm(p * 11.0 + seed * 1.7, 2))
            c = c * (0.9 + 0.2 * tone[:, None])
            c = _mix(c, dark, spots * 0.55)
        elif kind == "coral":
            tone = fbm(p * 1.8 + seed, 2)
            c = c * (0.92 + 0.16 * tone[:, None])
            pores = smooth(0.7, 0.8, vnoise(p * part.get("pore_freq", 13.0) + seed))
            c = _mix(c, dark, pores * 0.5)
            c = _mix(c, light, smooth(0.45, 1.0, zn[m]) * 0.3)          # tips catch the light
        elif kind == "brain":
            w1 = fbm(p * 1.6 + seed, 2) * 4.0
            v = np.sin((p[:, 0] * 0.7 + p[:, 1] * 0.7 + p[:, 2] * 0.4) * 11.0 + w1 * 1.6)
            groove = 1 - smooth(0.0, 0.28, np.abs(v))
            c = _mix(c, dark, groove * 0.7)
            c = _mix(c, light, smooth(0.5, 0.95, v) * 0.25)
        elif kind == "sponge":
            ang = np.arctan2(p[:, 1] - part.get("cy", 0), p[:, 0] - part.get("cx", 0))
            ridge = np.sin(ang * part.get("ridges", 7))
            c = _mix(c, dark, smooth(0.4, 0.95, -ridge) * 0.4)
            c = _mix(c, light, smooth(0.6, 0.98, zn[m]) * 0.35)
        elif kind in ("shell", "barnacle", "turban"):
            ctr = np.array(part.get("center", (0, 0, 0)), float)
            ax = np.array(part.get("axis", (0, 0, 1)), float)
            ax = ax / np.linalg.norm(ax)
            ref = np.array(part.get("ref", (1, 0, 0)), float)
            ref = ref - ax * ref.dot(ax)
            ref = ref / max(np.linalg.norm(ref), 1e-9)
            ref2 = np.cross(ax, ref)
            d = p - ctr
            h = d @ ax
            rr = np.hypot(d @ ref, d @ ref2)
            ang = np.arctan2(d @ ref2, d @ ref)
            if kind == "shell":                                 # scallop: radial ribs + growth lines
                R = part.get("R", 0.4)
                sp = math.radians(part.get("rib_spacing_deg", 16.67))
                off = math.radians(part.get("rib_offset_deg", 8.33))
                rib = np.cos((np.abs(ang) - off) * 2 * math.pi / sp)
                c = _mix(c, dark, smooth(0.2, 1.0, -rib) * 0.6)
                c = _mix(c, light, smooth(0.4, 1.0, rib) * 0.45)
                c = _mix(c, lin(part.get("rim_tint", "#E79A86")), smooth(0.45, 1.0, rr / R) * 0.5)
                c = c * (0.96 + 0.04 * np.sin(rr * 55.0)[:, None])
            elif kind == "barnacle":    # a few big plates, mottled sand/beige/teal, algae foot, slit lid
                H = part.get("H", 0.3)
                R = part.get("R", 0.3)
                npl = part.get("plates", 6)
                hn = np.clip(h / H, 0.0, 1.2)
                # each plate its own tone, a narrow dark seam where two plates meet (the facet edges)
                pl = np.floor((ang % (2 * math.pi)) / (2 * math.pi) * npl)
                c = c * (1 + (rnd(pl * 3.7 + seed * 1.3) - 0.5)[:, None] * 0.16)
                seam = 1 - smooth(0.0, 0.2, np.abs(np.sin(ang * npl / 2.0)))
                c = _mix(c, dark, seam * (hn < 0.97) * 0.32)
                # crusty mottling: beige and teal-green patches, faint growth ridges
                q = p / max(R, 0.05)
                m1 = fbm(np.c_[q * 1.8, np.full(k, seed + 0.3)], 3)
                m2 = fbm(np.c_[q * 2.6 + 7.0, np.full(k, seed + 2.1)], 2)
                c = _mix(c, lin("#AE9A78"), smooth(0.4, 0.7, m1) * 0.65)
                c = _mix(c, lin("#88A193"), smooth(0.5, 0.75, m2) * 0.5)
                c = c * (0.96 + 0.04 * np.sin(hn * 22.0))[:, None]
                # vertical ribs down each plate (3 per plate, a little wavy): from the front they
                # read as rays round the opening, the barnacle look, not a smooth hex nut
                flank = smooth(0.08, 0.25, hn) * (1 - smooth(0.9, 0.97, hn))
                rib = np.sin((ang + 0.06 * np.sin(hn * 9.0 + seed)) * npl * 3.0 + seed * 0.7)
                c = _mix(c, dark, smooth(0.35, 1.0, rib) * 0.3 * flank)
                c = _mix(c, light, smooth(0.5, 1.0, -rib) * 0.18 * flank)
                # algae ring at the foot
                c = _mix(c, lin("#4E8C7A"), (1 - smooth(0.05, 0.5, hn)) * 0.8)
                # the lid: a small diamond of teal-grey plates crossed by a softer slit, no pupil
                u = d @ ref
                v = d @ ref2
                top = smooth(0.8, 0.88, hn)
                dm = np.abs(u) / (0.27 * R) + np.abs(v) / (0.145 * R)
                c = _mix(c, lin("#AE9A78"), top * (1 - smooth(0.9, 1.6, dm)) * 0.4)
                c = _mix(c, lin("#7F918A"), top * (1 - smooth(0.85, 1.0, dm)) * 0.75)
                slit = (1 - smooth(0.025 * R, max(0.05 * R, 0.012), np.abs(v))) * (1 - smooth(0.55, 0.9, dm))
                c = _mix(c, lin("#3E5552"), top * slit * 0.55)
            else:                                               # turban: spiral bands
                ph = ang / (2 * math.pi) + h * part.get("turns", 9.0)
                band = smooth(0.55, 0.7, np.abs(np.sin(ph * math.pi)))
                c = _mix(c, lin(part.get("band", "#9A5A3C")), band * 0.75)
        elif kind == "seaweed":
            L = part.get("length", 1.5)
            v = np.clip(AUX[m][:, 1] / L, 0, 1)
            c = _mix(np.tile(dark, (k, 1)) * 1.2, c, smooth(0.0, 0.45, v))
            c = _mix(c, light, smooth(0.55, 1.0, v) * 0.45)
            vein = np.sin(AUX[m][:, 1] * 9.0 + AUX[m][:, 0] * 3.0)
            c = c * (0.95 + 0.06 * vein[:, None])
        # ---------------------------------------------------------- Helion patterns
        elif kind == "sandstone":
            tone = fbm(p * 0.8 + seed, 3)
            c = c * (0.91 + 0.18 * tone[:, None])
            speck = smooth(0.64, 0.74, fbm(p * 5.5 + seed * 1.3, 2))
            c = _mix(c, dark, speck * 0.22)
            if "blocks" in part:
                bw, bh = part["blocks"]
                z0 = part.get("block_z0", 0.0)
                side_y = np.abs(fn[:, 1]) >= np.abs(fn[:, 0])
                top = np.abs(fn[:, 2]) > 0.7
                u = np.where(side_y, p[:, 0], p[:, 1]) + part.get("block_u0", 0.0)
                w = np.where(top, p[:, 1], p[:, 2] - z0)
                row = np.floor(w / bh)
                q = u / bw + 0.5 * np.mod(row, 2)
                col_i = np.floor(q)
                fu = q - col_i
                fw = w / bh - row
                sw = part.get("seam", 0.035)
                seam = np.maximum(1 - smooth(0.0, sw / bw, np.minimum(fu, 1 - fu)),
                                  1 - smooth(0.0, sw / bh, np.minimum(fw, 1 - fw)))
                c = c * (1 + (rnd(col_i * 5.1 + row * 3.7 + seed) - 0.5)[:, None] * 0.12)
                c = _mix(c, lin(PAL["sandjoint"][0]) * 0.9, seam * 0.75)
        elif kind == "coins":
            # a heap of coins: 3D Voronoi cells, each a coin face cut by its neighbours
            cs = part.get("cell", 0.2)
            R = part.get("coin_r", 0.11)
            q = p / cs
            i0 = np.floor(q)
            b1 = np.full(k, 9.0)
            b2 = np.full(k, 9.0)
            bid = np.zeros(k)
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    for dz in (-1, 0, 1):
                        cc = i0 + np.array([dx, dy, dz], float)
                        jx = _hash3(cc[:, 0], cc[:, 1], cc[:, 2])
                        jy = _hash3(cc[:, 0] + 17.0, cc[:, 1] + 3.0, cc[:, 2])
                        jz = _hash3(cc[:, 0], cc[:, 1] + 31.0, cc[:, 2] + 7.0)
                        fp = cc + 0.15 + 0.7 * np.stack([jx, jy, jz], 1)
                        d = np.linalg.norm(q - fp, axis=1)
                        closer = d < b1
                        b2 = np.where(closer, b1, np.minimum(b2, d))
                        bid = np.where(closer, jx * 7.0 + jy * 3.0, bid)
                        b1 = np.where(closer, d, b1)
            r = b1 * cs
            c = c * (0.9 + 0.2 * rnd(bid))[:, None]
            face = 1 - smooth(R * 0.78, R * 0.88, r)
            rim = smooth(R * 0.62, R * 0.72, r) * (1 - smooth(R * 0.86, R * 0.95, r))
            gap = smooth(R * 0.92, R * 1.2, r)
            border = 1 - smooth(0.0, 0.07, (b2 - b1))
            c = _mix(c, light, face * 0.18 + face * (1 - smooth(0.0, R * 0.5, r)) * 0.3)
            c = _mix(c, dark, rim * 0.5)
            c = _mix(c, dark * 0.75, np.maximum(gap * 0.85, border * 0.85))
        elif kind == "coin":
            # a single coin, or a stack (coin_t = coin thickness): rim rings on the faces,
            # grooves between the coins on the side of a stack
            ctr = np.array(part.get("center", (0, 0, 0)), float)
            ax = np.array(part.get("axis", (0, 0, 1)), float)
            ax = ax / np.linalg.norm(ax)
            d = p - ctr
            h = d @ ax
            rr = np.linalg.norm(d - h[:, None] * ax, axis=1)
            R = part.get("R", 0.16)
            facing = np.abs(fn @ ax) > 0.7
            ring = smooth(R * 0.6, R * 0.68, rr) * (1 - smooth(R * 0.74, R * 0.82, rr))
            c = np.where(facing[:, None], _mix(c, dark, ring * 0.55), c)
            dot = 1 - smooth(R * 0.16, R * 0.24, rr)
            c = np.where(facing[:, None], _mix(c, light, dot * 0.5), c)
            if part.get("coin_t"):
                t = part["coin_t"]
                zz = (h - part.get("h0", 0.0)) / t
                fr = zz - np.floor(zz)
                groove = 1 - smooth(0.0, 0.16, np.minimum(fr, 1 - fr))
                cid = np.floor(zz)
                side = ~facing
                c = np.where(side[:, None], c * (1 + (rnd(cid * 3.3 + seed) - 0.5) * 0.16)[:, None], c)
                c = np.where(side[:, None], _mix(c, dark * 0.8, groove * 0.75), c)
            else:
                ang = np.arctan2(d @ np.cross(ax, [0.31, 0.47, 0.83]), d @ np.cross(ax, np.cross(ax, [0.31, 0.47, 0.83])))
                mill = np.sin(ang * 26.0)
                side = ~facing
                c = np.where(side[:, None], _mix(c, dark, smooth(0.3, 1.0, mill) * 0.35)[...], c)
        elif kind == "gem":
            Ld = np.array([-0.45, 0.55, 0.7])
            Ld = Ld / np.linalg.norm(Ld)
            f = fn @ Ld
            c = _mix(np.tile(dark, (k, 1)), np.tile(base, (k, 1)), smooth(-0.7, 0.05, f))
            c = _mix(c, light, smooth(0.35, 0.95, f) * 0.75)

        # hand-painted light from above (Roblox also lights it; keep it modest)
        up = np.clip(n[:, 2], 0, 1)
        down = np.clip(-n[:, 2], 0, 1)
        c = _mix(c, light, up * part.get("top_light", 0.22))
        c = _mix(c, dark, down * 0.45)
        c = c * (0.86 + 0.14 * zn[m][:, None]) if part.get("height_grad", True) else c
        # AO folds dark, edges light on convex turns
        aom = AO[m]
        c = c * (part.get("ao_floor", 0.5) + (1 - part.get("ao_floor", 0.5)) * aom ** 0.8)[:, None]
        convex = smooth(0.72, 0.92, aom)
        eh = np.maximum(ED[m] * convex, EF[m] * 0.85) * part.get("edge_light", 0.55)
        c = _mix(c, light, np.clip(eh, 0, 1))
        col[m] = c
        cls[m] = part.get("gclass", GRADE_CLASS.get(st, 0))

    # stamps (a stamp may carry its own grade class: a turquoise band on wood stays turquoise)
    for s in asset.stamps:
        sel = np.ones(len(P), bool) if s["pids"] is None else np.isin(pid, list(s["pids"]))
        nrm = np.array(s["n"])
        d = P - np.array(s["pos"])
        sel &= (FN @ nrm > s.get("facing", 0.7)) & (np.abs(d @ nrm) < s.get("depth", 0.35))
        if not sel.any():
            continue
        x = d[sel] @ np.array(s["right"]) / s["size"]
        y = d[sel] @ np.array(s["up"]) / s["size"]
        global _AA_MIN
        _AA_MIN = 0.6 * getattr(asset, "texel", 0.0) / s["size"]
        a, ctab = STAMPS[s["kind"]](x, y, s, P[sel])
        _AA_MIN = 0.0
        a = np.clip(a, 0, 1)
        col[sel] = _mix(col[sel], ctab, a)
        if "gclass" in s:
            sub = cls[sel]
            sub[a > 0.5] = s["gclass"]
            cls[sel] = sub
    if extra_fn:
        ctx = dict(P=P, N=N, FN=FN, pid=pid, col=col, cls=cls, AUX=AUX, AO=AO, zn=zn)
        extra_fn(asset, ctx)
        col, cls = ctx["col"], ctx["cls"]

    rgb = np.zeros((size, size, 3))
    rgb[idx] = np.clip(col, 0, 1)
    cmap = np.zeros((size, size), np.int32)
    cmap[idx] = cls
    return rgb, hit, cmap

# ---- stamp shapes: (x, y) in units of stamp size; return (alpha, linear colour)


def _sd_circle(x, y, cx, cy, r):
    return np.hypot(x - cx, y - cy) - r


# Helion: minimum anti-aliasing half-width, in the units of the stamp being drawn (set per
# stamp from the prop's texel size: a texel is ~0.04 stud at ~24 px/stud, so a stamp edge
# narrower than that stair-steps). AA_STUD is the same in studs (frieze, paint_fn bands).
_AA_MIN = 0.0
AA_STUD = 0.012


def _cov(sd, aa=0.025):
    aa = max(aa, _AA_MIN)
    return 1 - smooth(-aa, aa, sd)


def _sd_seg(x, y, ax, ay, bx, by, r):
    px, py, dx, dy = x - ax, y - ay, bx - ax, by - ay
    t = np.clip((px * dx + py * dy) / (dx * dx + dy * dy), 0, 1)
    return np.hypot(px - dx * t, py - dy * t) - r


def stamp_anchor(x, y, s, P):
    """A bold, iconic anchor (no text): ring, shank, stock, crown and two flukes."""
    w = 0.075
    ring = np.abs(_sd_circle(x, y, 0, 0.58, 0.13)) - w * 0.8
    shank = _sd_seg(x, y, 0, 0.45, 0, -0.42, w)
    stock = _sd_seg(x, y, -0.30, 0.30, 0.30, 0.30, w * 0.9)
    rr = np.hypot(x, y - 0.0)
    crown = np.abs(rr - 0.44) - w
    crown = np.maximum(crown, (y + 0.02))                      # lower half only
    # flukes: arrowheads at the crown tips pointing up and out
    def fluke(sx):
        tx, ty = x * sx - 0.44, y + 0.02
        return np.maximum(np.maximum(-ty - 0.02, ty - 0.20 + np.abs(tx) * 1.4), np.abs(tx) - 0.15)
    fl = np.minimum(fluke(1), fluke(-1))
    sd = np.minimum.reduce([ring, shank, stock, crown, fl])
    a = _cov(sd, 0.018)
    col = np.tile(lin(s.get("color", "#1C8C84")), (len(x), 1))
    if s.get("rim"):
        ow = s.get("rim_w", 0.045)
        col = _mix(np.tile(lin(s["rim"]), (len(x), 1)), col, a)
        a = _cov(sd - ow, 0.018)
    wear = smooth(0.25, 0.45, fbm(np.c_[x * 6, y * 6, np.full_like(x, 4.2)], 2))
    a = a * (0.8 + 0.2 * wear) * s.get("alpha", 0.95)
    return a, col


def _star_sd(x, y, r_out=0.5, r_in=0.22, pts=5, rot=math.pi / 2):
    ang = np.arctan2(y, x) - rot
    r = np.hypot(x, y)
    seg = 2 * math.pi / pts
    a = np.mod(ang + seg / 2, seg) - seg / 2
    # distance to the star edge, approximated by the radial profile
    t = np.abs(a) / (seg / 2)
    edge = r_out * (1 - t) + r_in * t
    edge = r_in + (r_out - r_in) * np.clip(1 - t, 0, 1) ** 1.6
    return r - edge


def _star5(x, y, r=0.5, rf=0.48):
    """Exact SDF of a straight-edged 5-point star, point up (after Inigo Quilez)."""
    k1x, k1y = 0.809016994375, -0.587785252292
    k2x, k2y = -k1x, k1y
    px, py = np.abs(x), y.copy()
    d = np.maximum(k1x * px + k1y * py, 0)
    px, py = px - 2 * d * k1x, py - 2 * d * k1y
    d = np.maximum(k2x * px + k2y * py, 0)
    px, py = px - 2 * d * k2x, py - 2 * d * k2y
    px = np.abs(px)
    py = py - r
    bax, bay = rf * -k1y - 0.0, rf * k1x - 1.0
    hh = np.clip((px * bax + py * bay) / (bax * bax + bay * bay), 0.0, r)
    return np.hypot(px - bax * hh, py - bay * hh) * np.sign(py * bax - px * bay)


def stamp_star(x, y, s, P):
    sd = _star5(x, y + 0.04)
    fill = _cov(sd + 0.03, 0.015)
    rim = _cov(np.abs(sd + 0.0) - 0.03, 0.015)
    col = np.tile(lin(s.get("color", "#FFF6D8")), (len(x), 1))
    col = _mix(col, lin(s.get("rim", "#C0610C")), np.clip(rim * (1 - fill), 0, 1))
    return np.maximum(fill, rim) * s.get("alpha", 1.0), col


def stamp_bolt(x, y, s, P):
    r = np.hypot(x, y)
    a = _cov(r - 1.0, 0.12)
    col = np.tile(lin(s.get("color", "#9CA6E2")), (len(x), 1))
    col = _mix(col, lin(s.get("rim", "#20244A")), smooth(0.55, 0.95, r))
    col = _mix(col, lin("#FFFFFF"), _cov(np.hypot(x + 0.3, y - 0.3) - 0.25, 0.1) * s.get("glint", 0.6))
    return a, col


def stamp_glint(x, y, s, P):
    ax, ay = np.abs(x), np.abs(y)
    g = np.maximum(1 - (ax / 1.0 + ay / 0.12), 0) + np.maximum(1 - (ax / 0.12 + ay / 1.0), 0)
    core = np.exp(-(x * x + y * y) / 0.02)
    a = np.clip(g * 1.6 + core, 0, 1) * s.get("alpha", 0.95)
    return a, np.tile(lin("#FFFFFF"), (len(x), 1))


def stamp_gem(x, y, s, P):
    sd = np.abs(x) + np.abs(y) * 0.8 - 0.5
    a = _cov(sd, 0.02)
    g0, g1, g2, g3 = s.get("gem_cols", ("#2FD6C6", "#0E7F78", "#9FF5EC", "#0B4F4A"))
    col = np.tile(lin(g0), (len(x), 1))
    col = _mix(col, lin(g1), ((x > 0) & (y < 0)).astype(float) * 0.8)
    col = _mix(col, lin(g2), ((x < 0) & (y > 0)).astype(float) * 0.8)
    col = _mix(col, lin(s.get("rim", g3)), _cov(np.abs(sd + 0.04) - 0.04, 0.012))
    col = _mix(col, lin("#FFFFFF"), _cov(np.hypot(x + 0.15, y - 0.2) - 0.07, 0.03))
    return a, col


def stamp_band(x, y, s, P):
    """A stripe across the stamp's up axis (painted rings on round parts use
    'zband' in extra_fn instead)."""
    a = _cov(np.abs(y) - 0.5, 0.04)
    return a, np.tile(lin(s.get("color", "#23B8AB")), (len(x), 1))


def stamp_bars(x, y, s, P):
    """Lantern window bars: a cross on the pane, frame-coloured."""
    sd = np.minimum(np.abs(x) - 0.035, np.abs(y) - 0.035)
    return _cov(sd, 0.008), np.tile(lin("#2A2F5A"), (len(x), 1))


def _sd_ellipse(x, y, cx, cy, rx, ry, rot=0.0):
    """Approximate signed distance to an ellipse (good enough for painted shapes)."""
    c, s = math.cos(rot), math.sin(rot)
    dx, dy = x - cx, y - cy
    u, v = dx * c + dy * s, -dx * s + dy * c
    k = np.sqrt((u / rx) ** 2 + (v / ry) ** 2)
    return (k - 1.0) * min(rx, ry)


def _layer(col, a, sd, fill, rim=None, rw=0.03, aa=0.012):
    """Paint one shape over (col, a): fill colour inside sd < 0, an outline of width rw."""
    f = _cov(sd, aa)
    col = _mix(col, np.tile(lin(fill), (len(sd), 1)), f)
    if rim:
        o = _cov(np.abs(sd) - rw, aa)
        col = _mix(col, np.tile(lin(rim), (len(sd), 1)), o)
        f = np.maximum(f, o)
    return col, np.maximum(a, f)


def sun8_sd(x, y, r0=0.26, R=0.5, gap=0.05, wb=0.09, short=0.74, rot=0.0, n=8):
    """Our 8-ray sun: a disc and n tapered rays, long and short in turn. Returns (disc, rays)."""
    r = np.hypot(x, y)
    a = np.arctan2(y, x) - rot - math.pi / 2
    seg = 2 * math.pi / n
    kk = np.round(a / seg)
    t = a - kk * seg
    Rk = np.where(np.mod(kk, 2) == 0, R, r0 + gap + (R - r0 - gap) * short)
    r1 = r0 + gap
    w = wb * np.clip((Rk - r) / np.maximum(Rk - r1, 1e-6), 0, 1)
    ray = np.maximum.reduce([r * np.abs(np.sin(t)) - w, r - Rk, r1 - r, -np.cos(t)])
    return r - r0, ray


def stamp_sun8(x, y, s, P):
    """The 8-ray sun of the zone (our motif): disc + rays, outlined."""
    disc, ray = sun8_sd(x, y, s.get("r0", 0.26), 0.5, s.get("gap", 0.05), s.get("wb", 0.09),
                        s.get("short", 0.74), s.get("rot", 0.0), s.get("rays", 8))
    col = np.tile(lin(s.get("color", "#D4A537")), (len(x), 1))
    a = np.zeros(len(x))
    rw = s.get("rim_w", 0.025)
    col, a = _layer(col, a, ray, s.get("ray_color", s.get("color", "#D4A537")), s.get("rim"), rw)
    col, a = _layer(col, a, disc, s.get("color", "#D4A537"), s.get("rim"), rw)
    if s.get("core"):
        col, a = _layer(col, a, disc + s.get("r0", 0.26) * 0.45, s["core"], None)
    return a * s.get("alpha", 1.0), col


def stamp_scarab(x, y, s, P):
    """Our winged scarab: oval body split down the back, head, six legs, spread wings with
    feather bands; optional small sun disc held above the head."""
    n = len(x)
    col = np.tile(lin(s.get("color", "#D4A537")), (n, 1))
    a = np.zeros(n)
    rim = s.get("rim", "#5A3A0C")
    wing = s.get("wing", "#1F7A78")
    if s.get("wings", True):
        for sx in (-1, 1):
            sd = _sd_ellipse(x, y, sx * 0.34, 0.06, 0.3, 0.12, rot=sx * 0.22)
            sd = np.maximum(sd, -sx * x + 0.08)                       # wing stops at the body
            col, a = _layer(col, a, sd, wing, rim, 0.022)
            # feather bands across the wing (gold lines)
            fb = np.abs(np.mod((sx * x - 0.12) / 0.085, 1.0) - 0.5) * 0.085 - 0.012
            inw = _cov(sd + 0.02, 0.01)
            col = _mix(col, np.tile(lin(s.get("feather", s.get("color", "#D4A537"))), (n, 1)),
                       inw * _cov(-fb, 0.006) * 0.9)
    legs = np.full(n, 9.0)
    for sx in (-1, 1):
        for (ax, ay, bx, by) in ((0.1, 0.1, 0.26, 0.2), (0.12, -0.04, 0.28, -0.1), (0.1, -0.16, 0.22, -0.32)):
            legs = np.minimum(legs, _sd_seg(x, y, sx * ax, ay, sx * bx, by, 0.02))
    col, a = _layer(col, a, legs, rim, None)
    body = _sd_ellipse(x, y, 0.0, -0.08, 0.15, 0.22)
    head = _sd_ellipse(x, y, 0.0, 0.19, 0.09, 0.07)
    col, a = _layer(col, a, np.minimum(body, head), s.get("color", "#D4A537"), rim, 0.02)
    split = np.maximum(np.abs(x) - 0.012, np.maximum(y - 0.08, -0.26 - y))
    col = _mix(col, np.tile(lin(rim), (n, 1)), _cov(split, 0.008) * 0.85)
    col = _mix(col, np.tile(lin(s.get("glow", "#FFF0B0")), (n, 1)),
               _cov(_sd_ellipse(x, y, -0.06, -0.02, 0.035, 0.07), 0.01) * 0.7)
    if s.get("sun"):
        sd = np.hypot(x, y - 0.36) - 0.085
        col, a = _layer(col, a, sd, s["sun"], rim, 0.018)
    return a * s.get("alpha", 1.0), col


def stamp_pip(x, y, s, P):
    """A die pip: inset disc, dark rim, small highlight."""
    r = np.hypot(x, y)
    a = _cov(r - 0.5, 0.04)
    col = np.tile(lin(s.get("color", "#1F7A78")), (len(x), 1))
    col = _mix(col, lin(s.get("rim", "#0B3B3A")), smooth(0.32, 0.5, r))
    col = _mix(col, lin(s.get("glint_c", "#7FE0D6")), _cov(np.hypot(x + 0.16, y - 0.16) - 0.13, 0.05) * 0.8)
    return a, col


def stamp_maskface(x, y, s, P):
    """The sarcophagus mask (original, a gold MASK not a portrait): dark lapis almond eyes
    with a long lapis flick, straight lapis brows, a soft nose shade, a short dark mouth
    line. No whites, pupils or lips. Units: face height ~1 (the stamp size)."""
    n = len(x)
    col = np.tile(lin(s.get("ink", "#0E4645")), (n, 1))
    a = np.zeros(n)
    sd = np.full(n, 9.0)
    for sx in (-1, 1):
        cx, cy = sx * 0.19, 0.1
        up_c = np.hypot(x - cx, y - (cy - 0.13)) - 0.19
        lo_c = np.hypot(x - cx, y - (cy + 0.11)) - 0.17
        eye = np.maximum(up_c, lo_c)
        flick = _sd_seg(x, y, cx + sx * 0.11, cy - 0.005, cx + sx * 0.23, cy - 0.045, 0.02)
        brow = _sd_seg(x, y, sx * 0.07, 0.25, sx * 0.31, 0.245, 0.024)
        sd = np.minimum.reduce([sd, eye, flick, brow])
    a = np.maximum(a, _cov(sd, 0.01))
    shade = lin(s.get("shade", "#94600F"))
    nose = _sd_seg(x, y, 0.035, 0.04, 0.05, -0.12, 0.016)
    mouth = _sd_seg(x, y, -0.08, -0.25, 0.08, -0.25, 0.014)
    m2 = np.minimum(nose, mouth)
    col = _mix(col, np.tile(shade, (n, 1)), _cov(m2, 0.01) * (1 - _cov(sd, 0.01)))
    a = np.maximum(a, _cov(m2, 0.01) * 0.8)
    return a * s.get("alpha", 1.0), col


def stamp_cardback(x, y, s, P):
    """Back of an oversized golden card (decor, no suits, no faces): a lapis panel inside
    a gold border, a thin bright-gold line round the panel, our 8-ray sun in the middle,
    small gold triangles in the panel corners. Units: studs / size (size 1 = studs)."""
    n = len(x)
    pw, ph = s.get("pw", 0.5), s.get("ph", 0.8)
    col = np.tile(lin(s.get("panel", "#1F7A78")), (n, 1))
    a = np.zeros(n)
    box_sd = np.maximum(np.abs(x) - pw, np.abs(y) - ph)
    col, a = _layer(col, a, box_sd, s.get("panel", "#1F7A78"), s.get("line", "#F2C443"), 0.022)
    inner = np.maximum(np.abs(x) - (pw - 0.07), np.abs(y) - (ph - 0.07))
    col = _mix(col, np.tile(lin(s.get("line", "#F2C443")), (n, 1)), _cov(np.abs(inner) - 0.01, 0.008) * 0.9)
    for sx in (-1, 1):
        for sy in (-1, 1):
            tx, ty = sx * x - (pw - 0.12), sy * y - (ph - 0.12)
            tri = np.maximum.reduce([tx - 0.03, ty - 0.03, -(tx + ty) - 0.05])
            col = _mix(col, np.tile(lin(s.get("line", "#F2C443")), (n, 1)), _cov(tri, 0.008))
    disc, ray = sun8_sd(x / s.get("sun", 0.8), y / s.get("sun", 0.8))
    sd = np.minimum(disc, ray) * s.get("sun", 0.8)
    col, a2 = _layer(col, a, sd, s.get("sun_c", "#F2C443"), s.get("sun_rim", "#7A4E0E"), 0.016)
    return np.maximum(a, a2) * s.get("alpha", 1.0), col


STAMPS = dict(bars=stamp_bars, anchor=stamp_anchor, star=stamp_star, bolt=stamp_bolt, glint=stamp_glint,
              gem=stamp_gem, band=stamp_band, sun8=stamp_sun8, scarab=stamp_scarab, pip=stamp_pip,
              maskface=stamp_maskface, cardback=stamp_cardback)


def frieze(u, z, z0, z1, period=None, lines=0.07):
    """The lapis + gold triangle frieze across a band z0..z1 (u = distance along the
    surface). Returns (triangle alpha, gold line alpha): upward lapis triangles on the
    background, a gold line along the top and the bottom of the band."""
    h = z1 - z0
    period = period or h * 1.25
    t = np.mod(u / period, 1.0)
    e = AA_STUD                                     # studs of anti-aliasing (>= ~0.6 texel)
    d_band = np.minimum(z - z0, z1 - z)             # > 0 inside the band
    inb = smooth(-e, e, d_band)
    inner_h = max(h - 2 * lines, 1e-6)
    w = (z - z0 - lines) / inner_h
    # signed distance (studs, roughly) to the triangle's slanted sides and its base
    slant = ((1 - np.abs(2 * t - 1)) - w) * min(inner_h, period / 2) * 0.7
    tri_a = smooth(-e, e, np.minimum(slant, np.minimum(z - z0 - lines, z1 - lines - z)))
    line_a = inb * (1 - smooth(-e, e, np.minimum(z - z0 - lines, z1 - lines - z)))
    return tri_a * inb, line_a

# ----------------------------------------------------------------- write, material, export


def save_srgb(rgb_lin, path):
    """WRITE sRGB BYTES (roblox-3d-model trap: a buffer left linear ships at half
    brightness). Mark the image Non-Color so Blender cannot encode it twice."""
    size = rgb_lin.shape[0]
    srgb = l2s(rgb_lin)
    img = bpy.data.images.new(os.path.basename(path)[:-4], size, size, alpha=True)
    img.colorspace_settings.name = "Non-Color"
    rgba = np.concatenate([srgb, np.ones((size, size, 1))], axis=2).astype(np.float32)
    img.pixels.foreach_set(rgba.ravel())
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    return srgb


def textured_material(ob, tex_path, name):
    m = ob.material_slots[0].material
    m.name = name
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bs = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tx = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(tex_path, check_existing=False)
    img.colorspace_settings.name = "sRGB"
    tx.image = img
    nt.links.new(tx.outputs["Color"], bs.inputs["Base Color"])
    nt.links.new(bs.outputs["BSDF"], out.inputs["Surface"])
    bs.inputs["Roughness"].default_value = 0.78
    bs.inputs["Metallic"].default_value = 0.0
    m.use_backface_culling = True
    return m


def triangulate(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()


def export_all(asset, outdir):
    ob = asset.obj
    me = ob.data
    if "UVm" in me.uv_layers:
        me.uv_layers.remove(me.uv_layers["UVm"])
    for a in ("pid", "edge"):
        if a in me.attributes:
            me.attributes.remove(me.attributes[a])
    ob.name = asset.name
    me.name = asset.name
    gam.select_only([ob], active=ob)
    fbx = os.path.join(outdir, asset.name + ".fbx")
    objp = os.path.join(outdir, asset.name + ".obj")
    glb = os.path.join(outdir, asset.name + ".glb")
    # RELATIVE: the shared atlas lives in ../atlas/, so the .fbx and .mtl point there
    bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, object_types={"MESH"},
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             axis_forward="-Z", axis_up="Y", use_mesh_modifiers=True,
                             mesh_smooth_type="OFF", path_mode="RELATIVE", embed_textures=False,
                             use_tspace=False, add_leaf_bones=False, bake_anim=False)
    bpy.ops.wm.obj_export(filepath=objp, export_selected_objects=True, export_materials=True,
                          path_mode="RELATIVE", forward_axis="NEGATIVE_Z", up_axis="Y",
                          export_triangulated_mesh=True, export_uv=True, export_normals=True,
                          apply_modifiers=True)
    bpy.ops.export_scene.gltf(filepath=glb, use_selection=True, export_format="GLB",
                              export_yup=True, export_apply=True, export_image_format="NONE"
                              if False else "AUTO")
    return dict(fbx=fbx, obj=objp, glb=glb)

# ----------------------------------------------------------------- review renders (EEVEE)


def _look_at(cam, target):
    d = Vector(target) - cam.location
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def setup_stage(ob, ground="#7C766F"):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    try:
        sc.eevee.taa_render_samples = 48
    except Exception:
        pass
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    w = sc.world or bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (*lin("#5D6280"), 1)
    bg.inputs["Strength"].default_value = 0.9
    # ground
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -0.001))
    gp = bpy.context.active_object
    gp.name = "_ground"
    gm = bpy.data.materials.new("_ground")
    gm.use_nodes = True
    gb = gm.node_tree.nodes.get("Principled BSDF")
    gb.inputs["Base Color"].default_value = (*lin(ground), 1)
    gb.inputs["Roughness"].default_value = 0.95
    gp.data.materials.append(gm)
    # key + fill (Roblox-like: bright sky fill, warm sun)
    sun = bpy.data.lights.new("_sun", "SUN")
    sun.energy = 3.2
    sun.angle = math.radians(8)
    sun.color = (1.0, 0.95, 0.86)
    so = bpy.data.objects.new("_sun", sun)
    sc.collection.objects.link(so)
    so.rotation_euler = (math.radians(42), 0, math.radians(35))
    fill = bpy.data.lights.new("_fill", "SUN")
    fill.energy = 0.8
    fill.color = (0.75, 0.82, 1.0)
    fo = bpy.data.objects.new("_fill", fill)
    sc.collection.objects.link(fo)
    fo.rotation_euler = (math.radians(60), 0, math.radians(-150))
    return gp


def render_views(ob, path, views=None, res=640, frame_pad=1.25, extra_objs=()):
    """2x2 sheet: three-quarter, gameplay top-down, front, back three-quarter."""
    sc = bpy.context.scene
    lo = Vector((min(v[0] for v in ob.bound_box), min(v[1] for v in ob.bound_box), min(v[2] for v in ob.bound_box)))
    hi = Vector((max(v[0] for v in ob.bound_box), max(v[1] for v in ob.bound_box), max(v[2] for v in ob.bound_box)))
    for e in extra_objs:
        for v in e.bound_box:
            p = e.matrix_world @ Vector(v)
            lo = Vector((min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)))
            hi = Vector((max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z)))
    c = (lo + hi) / 2
    rad = (hi - lo).length / 2 * frame_pad
    views = views or [("3q", 40, 28), ("top", 30, 62), ("front", 90, 12), ("back", 220, 30)]
    cam_d = bpy.data.cameras.new("_cam")
    cam_d.lens = 50
    cam = bpy.data.objects.new("_cam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_x = sc.render.resolution_y = res
    sc.render.film_transparent = False
    tiles = []
    # one temp file per process: parallel builds must not share it
    tmp = os.path.join(os.path.dirname(path), "_tmp_view_%d.png" % os.getpid())
    for name, az, el in views:
        dist = rad / math.tan(math.radians(36) / 2) * 1.05
        a, e = math.radians(az), math.radians(el)
        # azimuth measured from +X toward +Y; az 90 = looking from the front (+Y)
        cam.location = c + Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) * dist
        _look_at(cam, c)
        sc.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(tmp, check_existing=False)
        tiles.append(_img_to_np(im)[..., :3].copy())
        bpy.data.images.remove(im)
    os.remove(tmp)
    top = np.concatenate([tiles[0], tiles[1]], axis=1)
    bot = np.concatenate([tiles[2], tiles[3]], axis=1)
    sheet = np.concatenate([bot, top], axis=0)       # pixels are bottom-up
    h, w = sheet.shape[:2]
    img = bpy.data.images.new("_sheet", w, h, alpha=True)
    img.colorspace_settings.name = "Non-Color"     # values are already display-encoded
    img.pixels.foreach_set(np.concatenate([sheet, np.ones((h, w, 1), np.float32)], 2).ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    bpy.data.objects.remove(cam)
    return path

# ----------------------------------------------------------------- the pipeline
# The per-prop run() of quais_lib is gone: the decor set is built, packed into ONE
# atlas, painted and exported together by decor_props.py (build_set).
