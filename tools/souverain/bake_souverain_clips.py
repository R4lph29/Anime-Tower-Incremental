"""Bake the Dune Sovereign's clips into a Luau data module (rule 66).

Reads work/souverain/Souverain_des_Dunes_V2_Attacks.glb (read only) and work/souverain/attacks.json
and writes src/shared/Config/SouverainClips.luau:

- `bones`: the animated nodes (the glTF nodes with a channel in any clip);
- `parts`: mesh node name -> index of the bone that carries it (its nearest
  animated ancestor, the root when none);
- `clips[name]`: duration, loop, sample rate and, per bone, the samples of
  delta(t) = W_bone(t) * W_bone_rest^-1 in the model's glTF space (x, y, z,
  qx, qy, qz, qw). A part follows its bone rigidly, so its CFrame in the model
  frame is delta(t) * its rest CFrame (the client lerps between samples).

The root's horizontal motion (the dash, the jump's drift) is dropped: the
server's BossPattern moves Souverain on the floor. Its height is kept (the jump),
its squash scale is dropped (a CFrame has no scale).

Usage: python tools/souverain/bake_souverain_clips.py

Each clip gets the lowest rate of RATES whose lerp stays within TOLERANCE.
"""
import json
import math
import struct
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
GLB = ROOT / "work" / "souverain" / "Souverain_des_Dunes_V2_Attacks.glb"
ATTACKS = ROOT / "work" / "souverain" / "attacks.json"
OUT = ROOT / "src" / "shared" / "Config" / "SouverainClips.luau"
FPS = 24.0


def load_glb(path):
    data = path.read_bytes()
    off, js, binc = 12, None, None
    while off < len(data):
        clen, ctype = struct.unpack_from("<II", data, off)
        off += 8
        chunk = data[off : off + clen]
        off += clen
        if ctype == 0x4E4F534A:
            js = json.loads(chunk)
        elif ctype == 0x004E4942:
            binc = chunk
    return js, binc


js, binc = load_glb(GLB)
attacks = json.loads(ATTACKS.read_text(encoding="utf-8"))
nodes = js["nodes"]
parent = {}
for i, n in enumerate(nodes):
    for c in n.get("children", []):
        parent[c] = i


def accessor(i):
    a = js["accessors"][i]
    bv = js["bufferViews"][a["bufferView"]]
    width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
    o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.frombuffer(binc, dtype=np.float32, count=a["count"] * width, offset=o).reshape(
        a["count"], width
    ).astype(np.float64)


def quat_to_mat(q):
    x, y, z, w = q
    return np.array(
        [
            [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
            [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
            [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
        ]
    )


def mat_to_quat(m):
    t = m[0, 0] + m[1, 1] + m[2, 2]
    if t > 0:
        s = math.sqrt(t + 1.0) * 2
        w, x, y, z = 0.25 * s, (m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s
    elif m[0, 0] > m[1, 1] and m[0, 0] > m[2, 2]:
        s = math.sqrt(1.0 + m[0, 0] - m[1, 1] - m[2, 2]) * 2
        w, x, y, z = (m[2, 1] - m[1, 2]) / s, 0.25 * s, (m[0, 1] + m[1, 0]) / s, (m[0, 2] + m[2, 0]) / s
    elif m[1, 1] > m[2, 2]:
        s = math.sqrt(1.0 + m[1, 1] - m[0, 0] - m[2, 2]) * 2
        w, x, y, z = (m[0, 2] - m[2, 0]) / s, (m[0, 1] + m[1, 0]) / s, 0.25 * s, (m[1, 2] + m[2, 1]) / s
    else:
        s = math.sqrt(1.0 + m[2, 2] - m[0, 0] - m[1, 1]) * 2
        w, x, y, z = (m[1, 0] - m[0, 1]) / s, (m[0, 2] + m[2, 0]) / s, (m[1, 2] + m[2, 1]) / s, 0.25 * s
    q = np.array([x, y, z, w])
    q /= np.linalg.norm(q)
    if q[3] < 0:
        q = -q
    return q


def slerp(a, b, k):
    d = float(np.dot(a, b))
    if d < 0:
        b, d = -b, -d
    if d > 0.9995:
        q = a + (b - a) * k
        return q / np.linalg.norm(q)
    th = math.acos(d)
    return (math.sin((1 - k) * th) * a + math.sin(k * th) * b) / math.sin(th)


def rest_trs(i):
    n = nodes[i]
    return (
        np.array(n.get("translation", [0, 0, 0]), dtype=np.float64),
        np.array(n.get("rotation", [0, 0, 0, 1]), dtype=np.float64),
        np.array(n.get("scale", [1, 1, 1]), dtype=np.float64),
    )


def trs_mat(t, r, s):
    m = np.eye(4)
    m[:3, :3] = quat_to_mat(r) @ np.diag(s)
    m[:3, 3] = t
    return m


# channels of each clip: name -> node -> path -> (times, values)
clips = {}
animated = set()
for a in js["animations"]:
    per = {}
    for ch in a["channels"]:
        smp = a["samplers"][ch["sampler"]]
        node, path = ch["target"]["node"], ch["target"]["path"]
        per.setdefault(node, {})[path] = (accessor(smp["input"])[:, 0], accessor(smp["output"]))
        if path in ("translation", "rotation"):
            animated.add(node)
    clips[a["name"]] = per

root = js["scenes"][js.get("scene", 0)]["nodes"][0]
animated.add(root)


def sample(track, t, path):
    times, values = track
    if t <= times[0]:
        return values[0].copy()
    if t >= times[-1]:
        return values[-1].copy()
    j = int(np.searchsorted(times, t)) - 1
    k = (t - times[j]) / (times[j + 1] - times[j])
    if path == "rotation":
        return slerp(values[j], values[j + 1], k)
    return values[j] + (values[j + 1] - values[j]) * k


def world(i, per, t, cache):
    if i in cache:
        return cache[i]
    tr, ro, sc = rest_trs(i)
    chans = per.get(i, {}) if per is not None else {}
    if "translation" in chans:
        tr = sample(chans["translation"], t, "translation")
    if "rotation" in chans:
        ro = sample(chans["rotation"], t, "rotation")
    if i == root:
        tr = np.array([0.0, tr[1], 0.0])  # the server moves him on the floor
        sc = np.array([1.0, 1.0, 1.0])  # no squash: a CFrame has no scale
    m = trs_mat(tr, ro, sc)
    if i in parent:
        m = world(parent[i], per, t, cache) @ m
    cache[i] = m
    return m


bones = sorted(animated, key=lambda i: (i != root, nodes[i]["name"]))
bone_index = {b: k for k, b in enumerate(bones)}


def bone_of(i):
    j = i
    while j is not None:
        if j in animated:
            return j
        j = parent.get(j)
    return root


parts = {}
for i, n in enumerate(nodes):
    if "mesh" in n:
        name = n["name"]
        assert name not in parts, f"duplicate mesh node name {name}"
        parts[name] = bone_index[bone_of(i)] + 1

rest_cache = {}
rest = {b: world(b, None, 0.0, rest_cache) for b in bones}
rest_inv = {b: np.linalg.inv(rest[b]) for b in bones}

RATES = (8.0, 12.0, 24.0)  # samples per second tried, lowest first
LEVER = 6.0  # studs: the error is measured at a point this far from its bone (a hand on the hammer)
TOLERANCE = 0.25  # studs: the lowest rate under this, in sight, wins
worst = 0.0


def delta(b, per, t, cache):
    """delta(t) of bone b in the RootPart space: x, y, z, qx, qy, qz, qw."""
    global worst
    d = world(b, per, t + 1.0 / FPS, cache) @ rest_inv[b]  # frame 1 is at 1/24 s in the glTF
    rot = d[:3, :3]
    worst = max(worst, float(np.abs(rot @ rot.T - np.eye(3)).max()))
    q = mat_to_quat(rot)
    # the Roblox importer turns the glTF scene 180 degrees about y (x -> -x,
    # z -> -z, measured on the Motor6D C0s of the uploaded model): the same
    # turn applied to the delta keeps it in the model's Roblox space
    return np.array([-d[0, 3], d[1, 3], -d[2, 3], -q[0], q[1], -q[2], q[3]])


def bake(name, per, rate):
    info = attacks["clips"][name]
    duration = float(info["duration_s"])
    steps = max(1, int(math.ceil(duration * rate - 1e-9)))
    tracks = {b: [] for b in bones}
    for s in range(steps + 1):
        cache = {}
        for b in bones:
            tracks[b].append(delta(b, per, min(duration, s / rate), cache))
    entry = {"duration": duration, "loop": bool(info.get("loop", False)), "rate": rate, "tracks": {}}
    for b in bones:
        flat = np.array(tracks[b])
        if np.abs(flat - np.array([0, 0, 0, 0, 0, 0, 1])).max() < 1e-4:
            continue  # this bone does not move in this clip
        entry["tracks"][bone_index[b] + 1] = flat
    rm = info.get("root_motion", {})
    if "gone_frames" in rm or "underground_frames" in rm:
        # the dive: under the sand, out of sight
        a, b = rm.get("gone_frames") or rm["underground_frames"]
        entry["gone"] = ((a - 1) / FPS, (b - 1) / FPS)
    return entry


def lerp_error(name, per, entry):
    """The farthest a point LEVER studs from its bone strays, in sight, when
    the client lerps the samples instead of reading the 24 fps source."""
    err = 0.0
    gone = entry.get("gone")
    for f in range(int(entry["duration"] * FPS) + 1):
        t = f / FPS
        if gone and gone[0] <= t <= gone[1]:
            continue  # out of sight
        cache = {}
        for bi, flat in entry["tracks"].items():
            x = min(t * entry["rate"], len(flat) - 1.000001)
            j = int(x)
            k = x - j
            a, c = flat[j], flat[j + 1]
            pos = a[:3] + (c[:3] - a[:3]) * k
            q = slerp(a[3:], c[3:], k)
            exact = delta(bones[bi - 1], per, t, cache)
            ang = 2 * math.acos(min(1.0, abs(float(np.dot(q, exact[3:])))))
            err = max(err, float(np.linalg.norm(pos - exact[:3])) + ang * LEVER)
    return err


out_clips = {}
errors = {}
for name, per in clips.items():
    for rate in RATES:
        entry = bake(name, per, rate)
        errors[name] = lerp_error(name, per, entry)
        if errors[name] <= TOLERANCE:
            break
    out_clips[name] = entry

assert worst < 1e-6, f"a delta is not rigid: {worst}"

def num(x):
    s = f"{x:.4f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


lines = [
    "--!strict",
    "-- GENERATED by tools/souverain/bake_souverain_clips.py from work/souverain/Souverain_des_Dunes_V2_Attacks.glb",
    "-- (do not edit by hand: run the script again). the Dune Sovereign's clips as",
    "-- data (rule 66): for each clip, per moving bone, samples every 1/rate s of",
    "-- delta(t) = W_bone(t) * W_bone_rest^-1 in the space of the model's RootPart",
    "-- (studs, y up, he faces -z like a LookVector): x, y, z, qx, qy, qz, qw. A",
    "-- part follows its bone (`parts`: mesh name -> index in `bones`): its CFrame",
    "-- is RootPart * delta(t) * its rest offset from the RootPart. The root's horizontal motion and",
    "-- squash are dropped (the server moves him); its height is kept (the jump).",
    "-- `gone`: from, to (s) of the clip where he is out of sight (the jump).",
    "",
    "export type Clip = {",
    "\tduration: number,",
    "\tloop: boolean,",
    "\trate: number,",
    "\ttracks: { [number]: { number } },",
    "\tgone: { number }?,",
    "}",
    "",
    "local SouverainClips = {}",
    "",
    "SouverainClips.bones = {",
]
for b in bones:
    lines.append(f'\t"{nodes[b]["name"]}",')
lines.append("}")
lines.append("")
lines.append("SouverainClips.parts = {")
for name in sorted(parts):
    lines.append(f'\t["{name}"] = {parts[name]},')
lines.append("} :: { [string]: number }")
lines.append("")
# one row of samples per bone: StyLua would put every number on its own
# line (15K lines)
lines.append("-- stylua: ignore")
lines.append("SouverainClips.clips = {")
for name, e in out_clips.items():
    lines.append(f"\t{name} = {{")
    lines.append(f"\t\tduration = {num(e['duration'])},")
    lines.append(f"\t\tloop = {'true' if e['loop'] else 'false'},")
    lines.append(f"\t\trate = {num(e['rate'])},")
    if "gone" in e:
        lines.append(f"\t\tgone = {{ {num(e['gone'][0])}, {num(e['gone'][1])} }},")
    lines.append("\t\ttracks = {")
    for bi, flat in e["tracks"].items():
        values = ", ".join(num(v) for v in flat.reshape(-1))
        lines.append(f"\t\t\t[{bi}] = {{ {values} }},")
    lines.append("\t\t},")
    lines.append("\t},")
lines.append("} :: { [string]: Clip }")
lines.append("")
lines.append("return SouverainClips")
# LF line endings on every system (StyLua and .gitattributes want them)
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(lines) + "\n")
print(f"bones {len(bones)}, parts {len(parts)}, clips {list(out_clips)}")
for name, e in out_clips.items():
    print(name, e["duration"], "tracks", [nodes[bones[i - 1]]["name"] for i in e["tracks"]], "gone", e.get("gone"))
print("bytes", OUT.stat().st_size, "max rigidity error", worst)
for name, e in out_clips.items():
    print(f"  {name}: {e['rate']:g} samples/s, lerp error {errors[name]:.3f} studs at {LEVER:g} studs")
